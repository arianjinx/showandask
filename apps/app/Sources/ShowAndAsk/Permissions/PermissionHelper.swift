import AppKit
import ShowAndAskCore
import ShowAndAskMac

/// Walks the user through one permission: asks macOS to add the row, opens the pane, pins a drag
/// helper to the Settings window, and closes it when the grant lands. ONB-3, T1.4.
/// Never touches the overlay path: the panel is made on demand and the timer runs only while it shows.
final class PermissionHelper {
  static let shared = PermissionHelper()

  private static let trackInterval: TimeInterval = 0.15
  /// Settings swaps windows between panes, so a few empty reads in a row are normal.
  private static let missesBeforeGone = 12
  /// How long to wait for Settings to appear after opening it.
  private static let missesBeforeGiveUp = 80

  private var permission: Permission?
  private var panel: PermissionHelperPanel?
  private var watcher: PermissionWatcher?
  private var timer: Timer?
  private var seenSettings = false
  private var misses = 0

  /// The one entry point for every place that opens a Privacy pane.
  func guide(_ permission: Permission) {
    guard !permission.isGranted else { return }
    dismiss()
    self.permission = permission
    permission.request()
    permission.openSettings()
    let panel = PermissionHelperPanel(
      offersRelaunchLink: permission == .screenRecording,
      onClose: { [weak self] in self?.dismiss() },
      onRelaunch: { AppRelaunch.relaunch() })
    self.panel = panel
    let watcher = PermissionWatcher(permission) { [weak self] outcome in self?.handle(outcome) }
    watcher.start()
    self.watcher = watcher
    let timer = Timer(timeInterval: Self.trackInterval, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.track() }
    }
    timer.tolerance = Self.trackInterval / 4
    RunLoop.main.add(timer, forMode: .common)
    self.timer = timer
  }

  func dismiss() {
    timer?.invalidate()
    timer = nil
    watcher?.stop()
    watcher = nil
    panel?.orderOut(nil)
    panel = nil
    permission = nil
    seenSettings = false
    misses = 0
  }

  private func handle(_ outcome: PermissionWatcher.Outcome) {
    switch outcome {
    case .granted:
      dismiss()
      SystemStatus.shared.refresh()
      NSApp.activate()
    case .needsRelaunch:
      panel?.set(.relaunch)
    }
  }

  private func track() {
    guard let panel else { return }
    guard let settings = SettingsWindowLocator.frame() else {
      misses += 1
      if seenSettings ? misses >= Self.missesBeforeGone : misses >= Self.missesBeforeGiveUp { dismiss() }
      return
    }
    misses = 0
    seenSettings = true
    guard SettingsWindowLocator.isFrontmost else {
      panel.orderOut(nil)
      return
    }
    panel.setFrame(Self.frame(for: settings), display: true)
    if !panel.isVisible { panel.orderFrontRegardless() }
  }

  /// Quartz is global top-left; AppKit is bottom-left from the primary screen's top edge.
  private static func frame(for settings: Rect) -> NSRect {
    let top = NSScreen.screens.first?.frame.maxY ?? 0
    let screens = NSScreen.screens.map { screen -> Rect in
      let v = screen.visibleFrame
      return Rect(x: v.minX, y: top - v.maxY, width: v.width, height: v.height)
    }
    let visible = PermissionHelperAnchor.bestScreen(for: settings, among: screens)
      ?? Rect(x: 0, y: 0, width: 1440, height: 900)
    let size = PermissionHelperPanel.size
    let placed = PermissionHelperAnchor.place(panel: Size(width: size.width, height: size.height), over: settings, in: visible)
    return NSRect(x: placed.minX, y: top - placed.maxY, width: placed.width, height: placed.height)
  }
}
