import AppKit
import SwiftUI

/// The Settings window: a toolbar of panes, each a SwiftUI form bound to `SettingsStore`, so every
/// change applies at once. Each pane sizes the window to its own content. SET-1, T6.3.
final class SettingsWindow: NSObject, NSToolbarDelegate, NSWindowDelegate {
  static let paneKey = "settingsPane"
  /// Posted as the window closes, so a shortcut recorder stops and the hotkeys register again. SET-2.
  static let willClose = Notification.Name("ShowAndAskSettingsWillClose")

  private let window = NSWindow(
    contentRect: NSRect(x: 0, y: 0, width: 480, height: 300), styleMask: [.titled, .closable], backing: .buffered, defer: true)
  private let toolbar = NSToolbar(identifier: "ShowAndAskSettings")
  private let pages: [SettingsPane: NSHostingController<AnyView>]
  private var shown = false

  init(store: SettingsStore, onRecording: @escaping (Bool) -> Void) {
    pages = Dictionary(uniqueKeysWithValues: SettingsPane.allCases.map { pane in
      let page = NSHostingController(rootView: AnyView(pane.view(store: store, onRecording: onRecording)))
      page.sizingOptions = [.preferredContentSize]
      return (pane, page)
    })
    super.init()
    window.isReleasedWhenClosed = false
    window.delegate = self
    toolbar.delegate = self
    toolbar.allowsUserCustomization = false
    toolbar.displayMode = .iconAndLabel
    window.toolbar = toolbar
    window.toolbarStyle = .preference
  }

  func show() {
    if !shown {
      let saved = SettingsPane(rawValue: UserDefaults.standard.string(forKey: Self.paneKey) ?? "") ?? .general
      select(saved)
      window.center()
      shown = true
    }
    NSApp.activate()
    window.makeKeyAndOrderFront(nil)
  }

  func show(_ pane: SettingsPane) {
    select(pane)
    show()
  }

  private func select(_ pane: SettingsPane) {
    guard let page = pages[pane] else { return }
    UserDefaults.standard.set(pane.rawValue, forKey: Self.paneKey)
    toolbar.selectedItemIdentifier = NSToolbarItem.Identifier(pane.rawValue)
    window.title = pane.title
    let top = window.frame.maxY
    window.contentViewController = page
    var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: page.view.fittingSize))
    frame.origin = NSPoint(x: window.frame.minX, y: top - frame.height)
    window.setFrame(frame, display: true, animate: window.isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
  }

  func windowWillClose(_ notification: Notification) {
    NotificationCenter.default.post(name: Self.willClose, object: self)
  }

  func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
    SettingsPane.allCases.map { NSToolbarItem.Identifier($0.rawValue) }
  }

  func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { toolbarAllowedItemIdentifiers(toolbar) }

  func toolbarSelectableItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { toolbarAllowedItemIdentifiers(toolbar) }

  func toolbar(
    _ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool
  ) -> NSToolbarItem? {
    guard let pane = SettingsPane(rawValue: itemIdentifier.rawValue) else { return nil }
    let item = NSToolbarItem(itemIdentifier: itemIdentifier)
    item.label = pane.title
    item.image = NSImage(systemSymbolName: pane.symbol, accessibilityDescription: pane.title)
    item.target = self
    item.action = #selector(paneChosen(_:))
    return item
  }

  @objc private func paneChosen(_ sender: NSToolbarItem) {
    guard let pane = SettingsPane(rawValue: sender.itemIdentifier.rawValue) else { return }
    select(pane)
  }
}
