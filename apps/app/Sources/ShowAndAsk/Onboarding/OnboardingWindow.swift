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

  /// `relaunched` skips the keys question and confirms Screen Recording, for the restart macOS needs
  /// after that grant.
  func show(relaunched: Bool = false) {
    if window == nil {
      let view = OnboardingView(
        store: store, status: .shared, relaunched: relaunched, finish: { [weak self] in self?.window?.close() },
        step: relaunched ? .ready : .keys)
      let host = NSHostingController(rootView: view)
      host.sizingOptions = [.preferredContentSize]
      let window = NSWindow(contentViewController: host)
      window.styleMask = [.titled, .closable, .fullSizeContentView]
      window.titlebarAppearsTransparent = true
      window.title = relaunched ? "ShowAndAsk" : "Welcome to ShowAndAsk"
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
