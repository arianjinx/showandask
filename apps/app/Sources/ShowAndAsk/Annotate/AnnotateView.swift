import AppKit
import ShowAndAskCore
import ShowAndAskMac

/// The annotate phase on one display's overlay: the frozen selection, the toolbar docked above,
/// the prompt panel below, and the canvas tools. ANN-1 to ANN-7, PRM-1 to PRM-4.
/// It fills the overlay panel's content view; its coordinates are the display's local points.
final class AnnotateView: NSView, NSTextFieldDelegate {
  private static let grabRadius = 8.0
  private static let minimumSelection = 8.0
  private static let minimumDrag = 4.0
  private static let panelWidths = 360.0...560.0
  private static let labelPadding = NSSize(width: 6, height: 3)
  private static let pillReach = 4.0
  private static let moveGlyph = "arrow.up.and.down.and.arrow.left.and.right"
  private static let moveHint = "Drag to move · or hold Space and drag inside"

  private enum Gesture {
    case idle
    case drawing(tool: Tool, start: Point, before: Shot)
    case moving(id: Int, last: Point, before: Shot)
    case reshaping(id: Int, handle: AnnotationHandle, before: Shot)
    case resizingSelection(SelectionHandle, before: Shot)
    /// Moves the whole selection. `pillOffset` is where the size pill sat from the selection's origin at the press.
    case movingSelection(press: Point, before: Shot, pillOffset: Point)
  }

  /// The cursor over the view: a resize arrow on the selection's corners and sides, a crosshair inside it,
  /// an open hand where a press would move the selection.
  private enum Pointer: Hashable {
    case resize(SelectionHandle), draw, text, arrow, move, moving

    var cursor: NSCursor {
      switch self {
      case .resize(let handle): NSCursor.frameResize(position: handle.framePosition, directions: .all)
      case .draw: .crosshair
      case .text: .iBeam
      case .arrow: .arrow
      case .move: .openHand
      case .moving: .closedHand
      }
    }
  }

  private struct TextEdit {
    let id: Int?
    let origin: Point
    let field: NSTextField
  }

  let frozen: FrozenDisplay
  private(set) var shot: Shot
  private(set) var tool: Tool = .arrow
  private(set) var color: MarkColor = .red
  private(set) var focus: AnnotateFocus = .canvas
  private(set) var selectedID: Int?
  /// The selection edges the arrow keys move: the last handle grabbed, bottom right at first. SEL-4.
  private(set) var activeEdges: Set<Edge> = [.right, .bottom]

  var onCopy: ((Shot) -> Void)?
  var onCancel: (() -> Void)?
  /// Starts a file drag of the current render from the Drag out button's mouse-down. The overlay
  /// coordinator wires it; the view stays open until the drop completes.
  var onDragOut: ((NSEvent) -> Void)?

  let promptPanel = PromptPanel()
  private let toolbar = AnnotateToolbar()
  private let canvasHost = CanvasHostView()
  private let canvas: CanvasLayers
  private let sizePill = PillView()
  private let sizeText = NSTextField(labelWithString: "")
  private var history: UndoStack<Shot>
  private var gesture = Gesture.idle
  private var textEdit: TextEdit?
  private var shownPointer: Pointer?
  private var isFinished = false
  private var spaceHeld = false
  private var pillHot = false {
    didSet { if pillHot != oldValue { sizePill.layer?.backgroundColor = Self.pillFill(hot: pillHot) } }
  }

  init(frozen: FrozenDisplay, shot: Shot) {
    self.frozen = frozen
    self.shot = shot
    self.history = UndoStack(shot)
    let frame = NSRect(origin: .zero, size: frozen.info.quartzFrame.size)
    self.canvas = CanvasLayers(frozen: frozen, bounds: NSRect(origin: .zero, size: frame.size))
    super.init(frame: frame)
    wantsLayer = true
    canvasHost.frame = bounds
    canvasHost.wantsLayer = true
    canvasHost.layer?.addSublayer(canvas.root)
    configureSizeLabel()
    [canvasHost, sizePill, toolbar, promptPanel].forEach(addSubview)
    wireChrome()
    promptPanel.text = shot.prompt
    refresh()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("AnnotateView is built in code") }

  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }

  override func becomeFirstResponder() -> Bool {
    focus = .canvas
    return true
  }

  override func resignFirstResponder() -> Bool {
    spaceHeld = false
    return true
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    setFocus(focus)
  }

  override func keyDown(with event: NSEvent) {
    if UInt32(event.keyCode) == KeyCode.space, focus == .canvas, event.modifierFlags.isDisjoint(with: [.command, .option, .control]) {
      if !event.isARepeat, !spaceHeld {
        spaceHeld = true
        refreshPointer()
      }
      return
    }
    if let press = KeyPress(event: event), handle(press) { return }
    super.keyDown(with: event)
  }

  override func keyUp(with event: NSEvent) {
    guard UInt32(event.keyCode) == KeyCode.space else { return super.keyUp(with: event) }
    spaceHeld = false
    refreshPointer()
  }

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    guard window?.firstResponder === self, let press = KeyPress(event: event) else {
      return super.performKeyEquivalent(with: event)
    }
    return handle(press) || super.performKeyEquivalent(with: event)
  }

  /// Runs what `press` means for the current focus. Returns false when the focused control should
  /// take the key itself, as letters do in the prompt. Section 9 "In annotate".
  @discardableResult
  func handle(_ press: KeyPress) -> Bool {
    perform(AnnotateKeys.action(for: press, promptFocused: focus == .prompt))
  }

  private func perform(_ action: AnnotateAction) -> Bool {
    switch action {
    case .copy: copyShot()
    case .cancel: cancelShot()
    case .newLine: promptPanel.insertNewLine()
    case .switchFocus: setFocus(focus.other)
    case .pickTool(let next): pick(next)
    case .cycleColor: cycleColor()
    case .undo: undo()
    case .redo: redo()
    case .deleteSelection: deleteSelection()
    case .nudge(let toward, let big): nudge(toward: toward, big: big)
    case .passThrough: return false
    }
    return true
  }

  func setFocus(_ next: AnnotateFocus) {
    finishTextEditing()
    focus = next
    window?.makeFirstResponder(next == .prompt ? promptPanel.textView : self)
  }

  private func copyShot() {
    guard !isFinished else { return }
    finishTextEditing()
    shot.prompt = promptPanel.text
    isFinished = true
    onCopy?(shot)
  }

  private func cancelShot() {
    guard !isFinished else { return }
    isFinished = true
    onCancel?()
  }

  private func pick(_ next: Tool) {
    tool = next
    refreshToolbar()
  }

  private func cycleColor() { pickColor(color.next) }

  private func pickColor(_ picked: MarkColor) {
    color = picked
    if let id = selectedID, let index = shot.annotations.firstIndex(where: { $0.id == id }) {
      var next = shot
      next.annotations[index].color = color
      commit(next)
    }
    refreshToolbar()
  }

  private func undo() {
    finishTextEditing()
    guard history.canUndo else { return }
    history.undo()
    apply(UndoRestore.restoring(history.current, over: shot))
  }

  private func redo() {
    finishTextEditing()
    guard history.canRedo else { return }
    history.redo()
    apply(UndoRestore.restoring(history.current, over: shot))
  }

  private func deleteSelection() {
    guard let id = selectedID else { return }
    selectedID = nil
    commit(MarkerNumbering.remove(id, from: shot))
  }

  private func nudge(toward: Edge, big: Bool) {
    guard let edge = activeEdges.first(where: { $0.isVertical == toward.isVertical }) else { return }
    let step = big ? SnapEngine.largeNudgeStep : SnapEngine.nudgeStep
    let sign: Double = toward == .left || toward == .top ? -1 : 1
    var next = shot
    next.selection = SnapEngine.nudge(
      shot.selection, edge: edge, by: sign * step, display: frozen.info.localBounds, grid: frozen.info.grid)
    guard next.selection != shot.selection else { return }
    commit(next)
  }

  private func placeMarker(at point: Point) {
    let placed = MarkerNumbering.addMarker(to: shot, at: point, color: color)
    commit(placed.shot)
    setFocus(.prompt)
    promptPanel.placeCursor(at: placed.cursor)
  }

  private func commit(_ next: Shot) {
    history.push(next)
    apply(next)
  }

  private func apply(_ next: Shot) {
    shot = next
    if let id = selectedID, !shot.annotations.contains(where: { $0.id == id }) { selectedID = nil }
    promptPanel.text = shot.prompt
    refresh()
  }

  override func mouseDown(with event: NSEvent) {
    let point = location(of: event)
    setFocus(.canvas)
    if (spaceHeld && shot.selection.contains(point)) || pillTarget.contains(point.cg) {
      startMovingSelection(at: point)
    } else if let grab = annotationHandle(at: point) {
      gesture = .reshaping(id: grab.id, handle: grab.handle, before: shot)
    } else if let handle = SelectionHandle.at(point, on: shot.selection, reach: Self.grabRadius) {
      gesture = .resizingSelection(handle, before: shot)
      for edge in handle.edges {
        activeEdges = activeEdges.filter { $0.isVertical != edge.isVertical }.union([edge])
      }
    } else if let id = AnnotationGeometry.hit(point, in: shot.annotations, textSize: AnnotatePalette.textSize) {
      selectedID = id
      if event.clickCount == 2, let annotation = annotation(id), case .text(let origin, _) = annotation.shape {
        beginTextEditing(at: origin, editing: annotation)
      } else {
        gesture = .moving(id: id, last: point, before: shot)
      }
    } else {
      selectedID = nil
      if shot.selection.contains(point) { startTool(at: point) }
    }
    refresh()
  }

  override func mouseDragged(with event: NSEvent) {
    let point = location(of: event)
    let inside = AnnotationGeometry.clamp(point, to: shot.selection)
    switch gesture {
    case .idle:
      return
    case .drawing(let tool, let start, let before):
      guard let shape = AnnotationGeometry.shape(for: tool, from: start, to: inside) else { return }
      var next = before
      next.annotations.append(Annotation(id: before.nextAnnotationID, shape: shape, color: color))
      next.nextAnnotationID += 1
      shot = next
    case .moving(let id, let last, let before):
      updateAnnotation(id) { AnnotationGeometry.moved($0, dx: point.x - last.x, dy: point.y - last.y) }
      gesture = .moving(id: id, last: point, before: before)
    case .reshaping(let id, let handle, _):
      updateAnnotation(id) { AnnotationGeometry.resized($0, dragging: handle, to: inside) }
    case .resizingSelection(let handle, let before):
      let display = frozen.info.localBounds
      shot.selection = frozen.info.grid.round(
        handle.resize(before.selection, to: point, in: display, minimum: Self.minimumSelection))
    case .movingSelection(let press, let before, _):
      shot.selection = SelectionMove.moved(
        before.selection, press: press, pointer: point, lockAxis: event.modifierFlags.contains(.shift),
        in: frozen.info.localBounds, grid: frozen.info.grid)
    }
    refresh()
  }

  override func mouseUp(with event: NSEvent) {
    switch gesture {
    case .idle:
      break
    case .drawing(_, let start, let before):
      let end = AnnotationGeometry.clamp(location(of: event), to: before.selection)
      if AnnotationGeometry.distance(from: start, to: end) < Self.minimumDrag { apply(before) } else { commit(shot) }
    case .moving(_, _, let before), .reshaping(_, _, let before), .resizingSelection(_, let before),
      .movingSelection(_, let before, _):
      if shot != before { commit(shot) }
    }
    gesture = .idle
    layoutChrome()
    shownPointer = nil
    showPointer(at: location(of: event))
  }

  override func updateTrackingAreas() {
    trackingAreas.forEach(removeTrackingArea)
    addTrackingArea(NSTrackingArea(
      rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .cursorUpdate, .activeAlways, .inVisibleRect],
      owner: self))
    super.updateTrackingAreas()
  }

  override func cursorUpdate(with event: NSEvent) {
    shownPointer = nil
    showPointer(at: location(of: event))
  }

  override func mouseEntered(with event: NSEvent) { cursorUpdate(with: event) }

  override func mouseMoved(with event: NSEvent) {
    showPointer(at: location(of: event))
  }

  /// Sets the cursor for what a press at `point` would do, only when that changes. A drag keeps the
  /// cursor it started with. SEL-4.
  private func showPointer(at point: Point) {
    guard case .idle = gesture else { return }
    pillHot = pillTarget.contains(point.cg)
    let pointer = pointer(at: point)
    guard pointer != shownPointer else { return }
    shownPointer = pointer
    pointer.cursor.set()
  }

  /// Puts the cursor right for the pointer's current spot, after Space goes down or up.
  private func refreshPointer() {
    guard let window else { return }
    showPointer(at: Point(cg: convert(window.mouseLocationOutsideOfEventStream, from: nil)))
  }

  /// The size pill's frame grown by `pillReach`, the grab area of the move handle.
  private var pillTarget: CGRect { sizePill.frame.insetBy(dx: -Self.pillReach, dy: -Self.pillReach) }

  private func startMovingSelection(at point: Point) {
    selectedID = nil
    let origin = shot.selection.origin
    let offset = Point(x: sizePill.frame.minX - origin.x, y: sizePill.frame.minY - origin.y)
    gesture = .movingSelection(press: point, before: shot, pillOffset: offset)
    pillHot = true
    shownPointer = .moving
    NSCursor.closedHand.set()
  }

  private func pointer(at point: Point) -> Pointer {
    if pillTarget.contains(point.cg) { return .move }
    let chrome = [toolbar, promptPanel].contains { $0.frame.contains(point.cg) }
    if chrome {
      let text = promptPanel.textView
      return text.convert(text.visibleRect, to: self).contains(point.cg) ? .text : .arrow
    }
    if annotationHandle(at: point) == nil, let handle = SelectionHandle.at(point, on: shot.selection, reach: Self.grabRadius) {
      return .resize(handle)
    }
    guard shot.selection.contains(point) else { return .arrow }
    return spaceHeld ? .move : .draw
  }

  private func startTool(at point: Point) {
    switch tool {
    case .marker: placeMarker(at: point)
    case .text: beginTextEditing(at: point, editing: nil)
    case .arrow, .box, .highlight, .redact: gesture = .drawing(tool: tool, start: point, before: shot)
    }
  }

  private func location(of event: NSEvent) -> Point {
    Point(cg: convert(event.locationInWindow, from: nil))
  }

  private func near(_ a: Point, _ b: Point) -> Bool {
    AnnotationGeometry.distance(from: a, to: b) <= Self.grabRadius
  }

  private func annotation(_ id: Int) -> Annotation? {
    shot.annotations.first { $0.id == id }
  }

  private func annotationHandle(at point: Point) -> (id: Int, handle: AnnotationHandle)? {
    guard let id = selectedID, let picked = annotation(id) else { return nil }
    return AnnotationGeometry.handles(of: picked.shape).first { near($0.1, point) }.map { (id, $0.0) }
  }

  private func updateAnnotation(_ id: Int, _ change: (AnnotationShape) -> AnnotationShape) {
    guard let index = shot.annotations.firstIndex(where: { $0.id == id }) else { return }
    shot.annotations[index].shape = change(shot.annotations[index].shape)
  }

  private func beginTextEditing(at origin: Point, editing existing: Annotation?) {
    let field = NSTextField(string: "")
    if case .text(_, let string) = existing?.shape { field.stringValue = string }
    field.isBordered = false
    field.drawsBackground = false
    field.focusRingType = .none
    field.font = AnnotatePalette.textFont
    field.textColor = AnnotatePalette.color(existing?.color ?? color)
    field.delegate = self
    field.frame = textFieldFrame(origin: origin, string: field.stringValue)
    addSubview(field, positioned: .below, relativeTo: sizePill)
    textEdit = TextEdit(id: existing?.id, origin: origin, field: field)
    window?.makeFirstResponder(field)
    refresh()
  }

  private func finishTextEditing() {
    guard let edit = textEdit else { return }
    textEdit = nil
    edit.field.delegate = nil
    edit.field.removeFromSuperview()
    let string = edit.field.stringValue
    var next = shot
    switch (edit.id, string.isEmpty) {
    case (nil, true):
      break
    case (nil, false):
      next.annotations.append(Annotation(id: next.nextAnnotationID, shape: .text(origin: edit.origin, string: string), color: color))
      next.nextAnnotationID += 1
    case (let id?, true):
      next = MarkerNumbering.remove(id, from: next)
    case (let id?, false):
      if let index = next.annotations.firstIndex(where: { $0.id == id }) {
        next.annotations[index].shape = .text(origin: edit.origin, string: string)
      }
    }
    if next != shot { commit(next) } else { refresh() }
  }

  private func textFieldFrame(origin: Point, string: String) -> NSRect {
    let size = AnnotatePalette.textSize(string + "  ")
    return NSRect(x: origin.x - 2, y: origin.y, width: size.width + 4, height: size.height + 2)
  }

  func controlTextDidChange(_ notification: Notification) {
    guard let edit = textEdit else { return }
    edit.field.frame = textFieldFrame(origin: edit.origin, string: edit.field.stringValue)
  }

  func controlTextDidEndEditing(_ notification: Notification) {
    finishTextEditing()
  }

  func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
    switch selector {
    case #selector(cancelOperation(_:)): cancelShot()
    case #selector(insertNewline(_:)), #selector(insertTab(_:)): setFocus(.canvas)
    default: return false
    }
    return true
  }

  private func refresh() {
    canvas.update(shot, chrome: CanvasChrome(selectedID: selectedID, editingTextID: textEdit?.id))
    refreshToolbar()
    layoutChrome()
  }

  private func refreshToolbar() {
    toolbar.show(tool: tool, color: color, canUndo: history.canUndo, canRedo: history.canRedo)
  }

  private func layoutChrome() {
    let display = frozen.info.localBounds
    let panelWidth = min(max(shot.selection.width, Self.panelWidths.lowerBound), Self.panelWidths.upperBound)
    let panelSize = Size(width: panelWidth, height: promptPanel.preferredHeight(width: panelWidth))
    let toolbarSize = Size(width: toolbar.frame.width, height: toolbar.frame.height)
    let docked = Docking.place(toolbar: toolbarSize, panel: panelSize, around: shot.selection, in: display)
    toolbar.frame = docked.toolbar.cg
    promptPanel.frame = docked.panel.cg
    promptPanel.needsLayout = true

    sizeText.attributedStringValue = Self.pillText(SizeLabel.text(for: shot.selection, scale: shot.scale))
    let textSize = sizeText.fittingSize
    let pill = Size(width: textSize.width + 2 * Self.labelPadding.width, height: textSize.height + 2 * Self.labelPadding.height)
    var origin = SizeLabel.origin(size: pill, selection: shot.selection, toolbar: docked.toolbar, panel: docked.panel, display: display)
    if case .movingSelection(_, _, let offset) = gesture {
      origin = Point(x: shot.selection.minX + offset.x, y: shot.selection.minY + offset.y)
    }
    sizePill.frame = Rect(origin: origin, size: pill).cg
    sizeText.frame = NSRect(origin: NSPoint(x: Self.labelPadding.width, y: Self.labelPadding.height), size: textSize)
  }

  private func configureSizeLabel() {
    sizeText.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
    sizeText.textColor = .white
    sizePill.wantsLayer = true
    sizePill.layer?.backgroundColor = Self.pillFill(hot: false)
    sizePill.layer?.cornerRadius = 5
    sizePill.addSubview(sizeText)
    sizePill.toolTip = Self.moveHint
    sizePill.setAccessibilityElement(true)
    sizePill.setAccessibilityRole(.handle)
    sizePill.setAccessibilityLabel("Move selection")
    sizePill.setAccessibilityHelp(Self.moveHint)
  }

  private static func pillFill(hot: Bool) -> CGColor {
    NSColor.black.withAlphaComponent(hot ? 0.85 : 0.7).cgColor
  }

  /// The move glyph, then the size, as one string so the label lays itself out. ANN-6.
  private static func pillText(_ size: String) -> NSAttributedString {
    let glyphFont = NSFont.systemFont(ofSize: 10, weight: .medium)
    let text = NSMutableAttributedString(
      attributedString: Keycap.symbol(moveGlyph, font: glyphFont, ink: NSColor.white.withAlphaComponent(0.85)))
    text.addAttribute(.kern, value: 4, range: NSRange(location: 0, length: text.length))
    text.append(NSAttributedString(string: size, attributes: [
      .font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium),
      .foregroundColor: NSColor.white,
    ]))
    return text
  }

  private func wireChrome() {
    toolbar.onPickTool = { [weak self] in self?.pick($0) }
    toolbar.onPickColor = { [weak self] in self?.pickColor($0) }
    toolbar.onUndo = { [weak self] in self?.undo() }
    toolbar.onRedo = { [weak self] in self?.redo() }
    promptPanel.onCopy = { [weak self] in self?.copyShot() }
    promptPanel.onCancel = { [weak self] in self?.cancelShot() }
    promptPanel.onDragOut = { [weak self] event in self?.onDragOut?(event) }
    promptPanel.onTextChange = { [weak self] text in self?.shot.prompt = text }
    promptPanel.onHeightChange = { [weak self] in self?.layoutChrome() }
    promptPanel.textView.onKey = { [weak self] press in self?.handle(press) ?? false }
    promptPanel.textView.onFocus = { [weak self] in self?.focus = .prompt }
  }
}

/// The size label, which takes its own clicks so a press on its text still reaches the move handle.
private final class PillView: NSView {
  override func hitTest(_ point: NSPoint) -> NSView? {
    frame.contains(point) ? self : nil
  }
}

private final class CanvasHostView: NSView {
  override var isFlipped: Bool { true }
  override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

extension SelectionHandle {
  /// The corner or side this handle sits on, for the resize cursor.
  var framePosition: NSCursor.FrameResizePosition {
    switch edges {
    case [.left, .top]: .topLeft
    case [.right, .top]: .topRight
    case [.left, .bottom]: .bottomLeft
    case [.right, .bottom]: .bottomRight
    case [.left]: .left
    case [.right]: .right
    case [.top]: .top
    default: .bottom
    }
  }
}
