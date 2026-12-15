import AppKit
import ShowAndAskCore

/// One display's capture surface: turns mouse and keys into `OverlayEvent`s and draws the scene
/// of the current phase. Its points are the display's local points. CAP-4 to CAP-8, SEL-1 to SEL-4.
final class CaptureView: NSView {
  private static let hintBarBottomGap: CGFloat = 48

  let displayID: CGDirectDisplayID
  var send: (OverlayEvent) -> Void = { _ in }
  /// Called when A is pressed while the bar offers element snapping.
  var onAllowElements: () -> Void = {}

  private let canvas = OverlayCanvas(frame: .zero)
  private let hintBar = HintBar()
  private var phase = OverlayPhase.closed
  private var scene: OverlayScene?
  private var spaceHeld = false
  private var lastDragPoint: Point?

  init(displayID: CGDirectDisplayID) {
    self.displayID = displayID
    super.init(frame: .zero)
    wantsLayer = true
    canvas.autoresizingMask = [.width, .height]
    addSubview(canvas)
    addSubview(hintBar)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("CaptureView is built in code") }

  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func hitTest(_ point: NSPoint) -> NSView? {
    super.hitTest(point) == nil ? nil : self
  }

  /// Gets ready for a capture of this display. Call before the panel shows.
  func prepare(frozen: CGImage?, scale: Double, elementsAvailable: Bool) {
    canvas.frozen = frozen
    canvas.scale = scale
    canvas.topBand = OverlayCanvas.topBand(of: window?.screen)
    hintBar.showsAccessibilityNotice = !elementsAvailable
    scene = nil
    spaceHeld = false
    lastDragPoint = nil
  }

  func render(_ machine: OverlayMachine) {
    phase = machine.phase
    let next = OverlayScene(machine, display: displayID)
    guard next != scene else { return }
    scene = next
    canvas.draw(next)
    if hintBar.show(next.hint) { needsLayout = true }
  }

  override func layout() {
    super.layout()
    canvas.frame = bounds
    let size = hintBar.fittingSize
    hintBar.frame = CGRect(
      x: ((bounds.width - size.width) / 2).rounded(), y: bounds.maxY - Self.hintBarBottomGap - size.height,
      width: size.width, height: size.height)
  }

  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    canvas.topBand = OverlayCanvas.topBand(of: window?.screen)
    canvas.applyColors()
  }

  override func updateTrackingAreas() {
    trackingAreas.forEach(removeTrackingArea)
    addTrackingArea(NSTrackingArea(
      rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .cursorUpdate, .activeAlways, .inVisibleRect],
      owner: self))
    super.updateTrackingAreas()
  }

  override func cursorUpdate(with event: NSEvent) { NSCursor.crosshair.set() }

  override func mouseEntered(with event: NSEvent) {
    guard capturing else { return }
    window?.makeKey()
    window?.makeFirstResponder(self)
    NSCursor.crosshair.set()
  }

  override func mouseMoved(with event: NSEvent) {
    NSCursor.crosshair.set()
    send(.mouseMoved(DisplayPoint(display: displayID, point: point(of: event))))
  }

  override func mouseDown(with event: NSEvent) {
    guard capturing else { return }
    window?.makeKey()
    send(.mouseDown(DisplayPoint(display: displayID, point: point(of: event))))
  }

  override func mouseDragged(with event: NSEvent) {
    let point = point(of: event)
    lastDragPoint = point
    send(.mouseDragged(point, Self.modifiers(event.modifierFlags), moving: spaceHeld))
  }

  override func mouseUp(with event: NSEvent) {
    lastDragPoint = nil
    send(.mouseUp(point(of: event), option: event.modifierFlags.contains(.option)))
  }

  override func flagsChanged(with event: NSEvent) {
    if case .choosing = phase { send(.optionChanged(event.modifierFlags.contains(.option))) }
    if capturing { send(.commandChanged(event.modifierFlags.contains(.command))) }
    guard case .dragging = phase, let lastDragPoint else { return }
    send(.mouseDragged(lastDragPoint, Self.modifiers(event.modifierFlags), moving: false))
  }

  override func keyUp(with event: NSEvent) {
    if UInt32(event.keyCode) == KeyCode.space { spaceHeld = false }
  }

  override func keyDown(with event: NSEvent) {
    switch UInt32(event.keyCode) {
    case KeyCode.escape: send(.cancel)
    case KeyCode.returnKey, KeyCode.enter: send(.take(option: event.modifierFlags.contains(.option)))
    case KeyCode.space: pressSpace(repeating: event.isARepeat)
    case KeyCode.tab: send(.cycle)
    case KeyCode.p: send(.togglePadding)
    case KeyCode.up: send(.parent)
    case KeyCode.down: send(.child)
    case KeyCode.a where hintBar.showsAccessibilityNotice: onAllowElements()
    default: break
    }
  }

  private var capturing: Bool {
    switch phase {
    case .choosing, .dragging: true
    case .closed, .annotating: false
    }
  }

  private func pressSpace(repeating: Bool) {
    spaceHeld = true
    guard !repeating, case .choosing = phase else { return }
    send(.toggleWindowMode)
  }

  private func point(of event: NSEvent) -> Point {
    let local = convert(event.locationInWindow, from: nil)
    return Point(x: local.x, y: local.y)
  }

  private static func modifiers(_ flags: NSEvent.ModifierFlags) -> DragModifiers {
    var modifiers: DragModifiers = []
    if flags.contains(.command) { modifiers.insert(.noSnap) }
    if flags.contains(.shift) { modifiers.insert(.square) }
    if flags.contains(.option) { modifiers.insert(.fromCenter) }
    return modifiers
  }
}
