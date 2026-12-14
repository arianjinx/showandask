import AppKit
import Carbon.HIToolbox
import ShowAndAskCore
import ShowAndAskMac

/// The floating thumbnail bottom-left of the active display for `ThumbnailClock.lifetime` after a copy. OUT-3, T5.5.
final class ThumbnailPanel {
  static let shared = ThumbnailPanel()

  private static let slideIn: CGFloat = 16
  private static let fadeDuration: TimeInterval = 0.2
  private static let settleCurve = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)

  /// Called when the person clicks the thumbnail or presses E over it.
  var onReopen: ((Shot, FrozenDisplay) -> Void)?

  private lazy var panel = Self.makePanel(content: card)
  private let card = ThumbnailCard()
  private var view: ThumbnailView { card.picture }
  private lazy var hoverKey = HoverKey(keyCode: kVK_ANSI_E) { [weak self] in self?.reopen() }
  private var current: (exported: ExportedShot, frozen: FrozenDisplay)?
  private var home = NSRect.zero
  private var clock: ThumbnailClock?
  private var expiry: Timer?
  private var ticker: Timer?
  private var load: Task<Void, Never>?

  init() {
    card.onInput = { [weak self] in self?.handle($0) }
  }

  func show(_ exported: ExportedShot, frozen: FrozenDisplay) {
    hide(animated: false)
    current = (exported, frozen)
    let selection = exported.shot.selection
    let size = card.arrange(forImage: CGSize(width: selection.width, height: selection.height))
    card.show(promptCopied: exported.promptCopied, delivery: exported.delivery, saveFailed: false)
    home = ThumbnailPlacement.frame(size: size, in: Self.screen(for: frozen.info.id).visibleFrame)
    view.fileURL = nil
    view.image = Self.placeholder(exported.shot, frozen)
    load(exported)
    appear()
    clock = ThumbnailClock(startingAt: .now)
    scheduleExpiry()
    startTicker()
  }

  /// Repeats twice a second while the card shows, so "closes in 6s" counts down.
  private func startTicker() {
    ticker?.invalidate()
    updateCountdown()
    let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.updateCountdown() }
    }
    RunLoop.main.add(timer, forMode: .common)
    ticker = timer
  }

  private func updateCountdown() {
    guard let clock else { return }
    card.showCountdown(left: clock.left(at: .now), paused: clock.runningSince == nil)
  }

  private func handle(_ input: ThumbnailInput) {
    switch input {
    case .hoverBegan:
      pause()
      hoverKey.activate()
    case .hoverEnded:
      hoverKey.deactivate()
      resume()
    case .click: reopen()
    case .sliding(let dx):
      panel.setFrameOrigin(NSPoint(x: home.minX + dx, y: home.minY))
      panel.alphaValue = max(0.2, 1 + dx / (ThumbnailGesture.dismissDistance * 3))
    case .slideEnded(let dx):
      ThumbnailGesture.dismisses(dx: dx) ? hide(animated: true) : settle()
    case .fileDragBegan:
      pause()
      panel.alphaValue = 0.5
    case .fileDragEnded(dropped: true): hide(animated: false)
    case .fileDragEnded(dropped: false):
      settle()
      resume()
    }
  }

  private func reopen() {
    guard let current else { return }
    hide(animated: false)
    onReopen?(current.exported.shot, current.frozen)
  }

  private func pause() {
    clock?.pause(at: .now)
    expiry?.invalidate()
    updateCountdown()
  }

  private func resume() {
    clock?.resume(at: .now)
    scheduleExpiry()
    updateCountdown()
  }

  private func scheduleExpiry() {
    expiry?.invalidate()
    guard let deadline = clock?.deadline else { return }
    let timer = Timer(fire: deadline, interval: 0, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self, self.clock?.isExpired(at: .now) == true else { return }
        self.hide(animated: true)
      }
    }
    RunLoop.main.add(timer, forMode: .common)
    expiry = timer
  }

  private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

  private func appear() {
    let start = reduceMotion ? home : home.offsetBy(dx: -Self.slideIn, dy: 0)
    panel.setFrame(start, display: false)
    panel.alphaValue = 0
    panel.orderFrontRegardless()
    NSAnimationContext.runAnimationGroup { context in
      context.duration = Self.fadeDuration
      context.timingFunction = CAMediaTimingFunction(name: .easeOut)
      panel.animator().setFrame(home, display: true)
      panel.animator().alphaValue = 1
    }
  }

  private func settle() {
    NSAnimationContext.runAnimationGroup { context in
      context.duration = Self.fadeDuration
      context.timingFunction = Self.settleCurve
      panel.animator().setFrame(home, display: true)
      panel.animator().alphaValue = 1
    }
  }

  /// Takes the thumbnail away and releases its E key.
  func hide(animated: Bool) {
    expiry?.invalidate()
    ticker?.invalidate()
    load?.cancel()
    hoverKey.deactivate()
    clock = nil
    current = nil
    guard panel.isVisible else { return }
    guard animated else { return panel.orderOut(nil) }
    let end = reduceMotion ? panel.frame : panel.frame.offsetBy(dx: -Self.slideIn * 2, dy: 0)
    let panel = panel
    NSAnimationContext.runAnimationGroup { context in
      context.duration = Self.fadeDuration
      context.timingFunction = Self.settleCurve
      panel.animator().setFrame(end, display: true)
      panel.animator().alphaValue = 0
    } completionHandler: { [weak self] in
      MainActor.assumeIsolated {
        if self?.current == nil { panel.orderOut(nil) }
      }
    }
  }

  /// Shows the rendered PNG once it is written, and only then lets the file be dragged. Says so when
  /// a shot that should have been saved was not. OUT-4.
  private func load(_ exported: ExportedShot) {
    load?.cancel()
    load = Task { [weak self] in
      let data = await exported.png()
      let saveFailed = exported.delivery.saves ? await exported.savedFile() == nil : false
      guard !Task.isCancelled, let self else { return }
      if saveFailed { self.card.show(promptCopied: exported.promptCopied, delivery: exported.delivery, saveFailed: true) }
      guard let data, let image = NSImage(data: data) else { return }
      self.view.image = image
      self.view.fileURL = exported.fileURL
    }
  }

  /// The frozen pixels of the selection, shown at once while the annotated PNG loads. None when a
  /// redaction would show through, since only the render destroys those pixels. ANN-4.
  private static func placeholder(_ shot: Shot, _ frozen: FrozenDisplay) -> NSImage? {
    guard !shot.hasRedactions else { return nil }
    let scale = frozen.info.scale
    let crop = CGRect(
      x: shot.selection.minX * scale, y: shot.selection.minY * scale,
      width: shot.selection.width * scale, height: shot.selection.height * scale)
    guard let cropped = frozen.image.cropping(to: crop) else { return nil }
    return NSImage(cgImage: cropped, size: NSSize(width: shot.selection.width, height: shot.selection.height))
  }

  private static func screen(for id: CGDirectDisplayID) -> NSScreen {
    let key = NSDeviceDescriptionKey("NSScreenNumber")
    return NSScreen.screens.first { ($0.deviceDescription[key] as? NSNumber)?.uint32Value == id } ?? NSScreen.main ?? NSScreen.screens[0]
  }

  private static func makePanel(content: NSView) -> NSPanel {
    let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    panel.level = .floating
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.hidesOnDeactivate = false
    panel.isReleasedWhenClosed = false
    panel.becomesKeyOnlyIfNeeded = true
    panel.animationBehavior = .none
    panel.contentView = content
    return panel
  }
}
