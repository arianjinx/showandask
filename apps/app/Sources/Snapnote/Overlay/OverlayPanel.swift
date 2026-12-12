import AppKit

/// A borderless panel over one display, above everything and on every Space, including over
/// full-screen apps and screen dimmers, which sit just above the screen saver level. Made once and
/// kept hidden, so showing it costs no window creation. CAP-1.
final class OverlayPanel: NSPanel {
  let displayID: CGDirectDisplayID
  let root = OverlayRootView()

  init(screen: NSScreen, displayID: CGDirectDisplayID) {
    self.displayID = displayID
    super.init(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.assistiveTechHighWindow)))
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    isFloatingPanel = true
    becomesKeyOnlyIfNeeded = false
    hidesOnDeactivate = false
    isReleasedWhenClosed = false
    isMovable = false
    hasShadow = false
    isOpaque = false
    backgroundColor = .clear
    animationBehavior = .none
    acceptsMouseMovedEvents = true
    contentView = root
    setFrame(screen.frame, display: false)
  }

  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }

  /// Shows `frozen` dimmed with `content` on top, and makes the panel key when `key` is true.
  func present(frozen: CGImage?, content: NSView, key: Bool) {
    root.frozen = frozen
    root.show(content)
    if key {
      makeKeyAndOrderFront(nil)
      makeFirstResponder(content)
    } else {
      orderFrontRegardless()
    }
  }

  /// Swaps the content and gives it the keyboard, keeping the frozen image.
  func swap(to content: NSView) {
    root.show(content)
    makeKeyAndOrderFront(nil)
    makeFirstResponder(content)
  }

  /// Hides the panel and lets go of the frozen image.
  func dismiss() {
    orderOut(nil)
    root.frozen = nil
    root.show(nil)
  }
}

/// The panel's content: the frozen display as the layer's contents, and one child view on top.
final class OverlayRootView: NSView {
  var frozen: CGImage? {
    didSet { needsDisplay = true }
  }

  init() {
    super.init(frame: .zero)
    wantsLayer = true
    layerContentsRedrawPolicy = .onSetNeedsDisplay
    autoresizesSubviews = true
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("OverlayRootView is built in code") }

  override var isFlipped: Bool { true }
  override var wantsUpdateLayer: Bool { true }

  override func updateLayer() {
    layer?.contentsGravity = .resize
    layer?.contents = frozen
  }

  func show(_ content: NSView?) {
    subviews = content.map { [$0] } ?? []
    guard let content else { return }
    content.frame = bounds
    content.autoresizingMask = [.width, .height]
  }
}
