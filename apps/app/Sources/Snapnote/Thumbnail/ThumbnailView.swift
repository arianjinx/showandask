import AppKit

/// What the person did to the thumbnail.
enum ThumbnailInput {
  case hoverBegan, hoverEnded
  case click
  /// A leftward drag or swipe in progress, `dx` points from where it began (negative is left).
  case sliding(dx: CGFloat)
  case slideEnded(dx: CGFloat)
  case fileDragBegan
  case fileDragEnded(dropped: Bool)
}

/// The picture inside the thumbnail panel. Turns mouse and trackpad input into `ThumbnailInput`,
/// and is the dragging source that drops the PNG file. OUT-3.
final class ThumbnailView: NSView, NSDraggingSource {
  private static let cornerRadius: CGFloat = 10

  var fileURL: URL?
  var onInput: ((ThumbnailInput) -> Void)?

  private var pressedAt: NSPoint?
  private var gesture = ThumbnailGesture.undecided
  private var swipeDX: CGFloat = 0

  var image: NSImage? {
    didSet { layer?.contents = image?.layerContents(forContentsScale: window?.backingScaleFactor ?? 2) }
  }

  override init(frame: NSRect) {
    super.init(frame: frame)
    wantsLayer = true
    layer?.cornerRadius = Self.cornerRadius
    layer?.cornerCurve = .continuous
    layer?.masksToBounds = true
    layer?.contentsGravity = .resizeAspectFill
    layer?.borderWidth = 1
    layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    setAccessibilityElement(true)
    setAccessibilityRole(.button)
    setAccessibilityLabel("Copied screenshot")
    setAccessibilityHelp("Click or press E to edit. Drag it into an app to drop the file. Drag left to dismiss.")
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("ThumbnailView is built in code") }

  override func updateLayer() {
    layer?.borderColor = NSColor.separatorColor.cgColor
  }

  override var wantsUpdateLayer: Bool { true }

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    trackingAreas.forEach(removeTrackingArea)
    addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
  }

  override func mouseEntered(with event: NSEvent) { onInput?(.hoverBegan) }
  override func mouseExited(with event: NSEvent) { onInput?(.hoverEnded) }

  override func mouseDown(with event: NSEvent) {
    pressedAt = NSEvent.mouseLocation
    gesture = .undecided
  }

  override func mouseDragged(with event: NSEvent) {
    guard let pressedAt else { return }
    let now = NSEvent.mouseLocation
    let dx = now.x - pressedAt.x
    if gesture == .undecided { gesture = ThumbnailGesture.classify(dx: dx, dy: now.y - pressedAt.y) }
    switch gesture {
    case .undecided: break
    case .dismiss: onInput?(.sliding(dx: min(0, dx)))
    case .dragFile: beginFileDrag(event)
    }
  }

  override func mouseUp(with event: NSEvent) {
    defer { pressedAt = nil }
    guard let pressedAt else { return }
    switch gesture {
    case .undecided: onInput?(.click)
    case .dismiss: onInput?(.slideEnded(dx: min(0, NSEvent.mouseLocation.x - pressedAt.x)))
    case .dragFile: break
    }
  }

  /// A two-finger swipe left. Natural scrolling reports deltas in the fingers' direction.
  override func scrollWheel(with event: NSEvent) {
    guard event.momentumPhase.isEmpty, !event.phase.isEmpty else { return }
    let fingerDX = event.isDirectionInvertedFromDevice ? event.scrollingDeltaX : -event.scrollingDeltaX
    if event.phase.contains(.began) { swipeDX = 0 }
    swipeDX = min(0, swipeDX + fingerDX)
    if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
      onInput?(.slideEnded(dx: swipeDX))
      swipeDX = 0
    } else {
      onInput?(.sliding(dx: swipeDX))
    }
  }

  override func keyDown(with event: NSEvent) {
    if event.charactersIgnoringModifiers?.lowercased() == "e" { onInput?(.click) } else { super.keyDown(with: event) }
  }

  private func beginFileDrag(_ event: NSEvent) {
    guard let fileURL, pressedAt != nil else { return }
    pressedAt = nil
    let item = NSDraggingItem(pasteboardWriter: fileURL as NSURL)
    item.setDraggingFrame(bounds, contents: image)
    onInput?(.fileDragBegan)
    beginDraggingSession(with: [item], event: event, source: self)
  }

  func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
    context == .outsideApplication ? .copy : []
  }

  func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
    onInput?(.fileDragEnded(dropped: !operation.isEmpty))
  }
}
