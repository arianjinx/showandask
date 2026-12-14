import AppKit
import SwiftUI

/// The one first-launch window. Closing it early counts as done: the keys stay as chosen, or the
/// fallback set when nothing was chosen, and Settings can change them later. ONB-1, T6.2.
final class OnboardingWindow: NSObject, NSWindowDelegate {
  private let store: SettingsStore
  private var window: NSWindow?

  init(store: SettingsStore) {
    self.store = store
  }

  /// `resumingAtPermissions` skips the keys question, for a relaunch that began in the permission steps.
  func show(resumingAtPermissions: Bool = false) {
    if window == nil {
      let step = resumingAtPermissions ? OnboardingFlow.permissionStep(SystemStatus.shared.granted) : .keys
      let view = OnboardingView(store: store, status: .shared, finish: { [weak self] in self?.window?.close() }, step: step)
      let host = NSHostingController(rootView: view)
      host.sizingOptions = [.preferredContentSize]
      let window = NSWindow(contentViewController: host)
      window.styleMask = [.titled, .closable, .fullSizeContentView]
      window.titlebarAppearsTransparent = true
      window.title = "Welcome to ShowAndAsk"
      window.isReleasedWhenClosed = false
      window.delegate = self
      window.center()
      self.window = window
    }
    NSApp.activate()
    window?.makeKeyAndOrderFront(nil)
  }

  func windowWillClose(_ notification: Notification) {
    store.settings.onboarded = true
    window = nil
  }
}
