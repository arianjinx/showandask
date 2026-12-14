import AppKit
import ShowAndAskCore
import ShowAndAskMac

final class AppDelegate: NSObject, NSApplicationDelegate {
  private var hotkeys: HotkeyCenter?
  private var statusMenu: StatusMenu?
  private var applied: ShortcutSet?
  private var recordingShortcut = false
  private let store = SettingsStore.shared
  private let status = SystemStatus.shared
  private lazy var settingsWindow = SettingsWindow(store: store) { [weak self] recording in
    self?.recordingShortcut = recording
    self?.applyShortcuts()
  }
  private lazy var onboarding = OnboardingWindow(store: store)

  func applicationDidFinishLaunching(_ notification: Notification) {
    OverlayCoordinator.shared.prepare()
    OverlayCoordinator.shared.onCopied = { exported, frozen in
      ThumbnailPanel.shared.show(exported, frozen: frozen)
    }
    OverlayCoordinator.shared.onOpenChange = { [weak self] open in
      self?.statusMenu?.showCapture(open: open)
      if open { ThumbnailPanel.shared.hide(animated: false) }
    }
    ThumbnailPanel.shared.onReopen = { shot, frozen in
      OverlayCoordinator.shared.reopen(shot, frozen: frozen)
    }
    hotkeys = HotkeyCenter { action, saves in
      switch action {
      case .captureArea: OverlayCoordinator.shared.begin(.area, saves: saves)
      case .captureFullScreen: OverlayCoordinator.shared.begin(.fullScreen, saves: saves)
      case .openTray, .repeatLastArea: break
      }
    }
    statusMenu = StatusMenu(model: { [store, status] in
      MenuModel(
        settings: store.settings, active: KeySet.active(store.settings, systemKeysOn: status.systemKeysOn),
        granted: status.granted, systemKeysOn: status.systemKeysOn)
    }, perform: { [weak self] in self?.perform($0) })
    NSApp.mainMenu = Self.mainMenu(target: self)
    status.start()
    followShortcuts()
    ShotOutput.shared.keepTemporaryFilesFresh()
    Signature.shared.enableLoginOnFirstRun()
    let relaunched = CommandLine.arguments.contains(AppRelaunch.resumeArgument)
    if relaunched || !store.settings.onboarded { onboarding.show(relaunched: relaunched) }
  }

  func applicationWillTerminate(_ notification: Notification) {
    ShotOutput.shared.flush()
  }

  /// Registers the active set, and again whenever the settings or the system keys change, so a
  /// recorded key or freed screenshot keys work without a relaunch. SET-2, ONB-2.
  private func followShortcuts() {
    withObservationTracking {
      applyShortcuts()
    } onChange: { [weak self] in
      Task { @MainActor in self?.followShortcuts() }
    }
  }

  /// While a recorder listens, no global key is held, so the recorder hears the combo.
  private func applyShortcuts() {
    let active = KeySet.active(store.settings, systemKeysOn: status.systemKeysOn)
    let next = recordingShortcut ? ShortcutSet(bindings: [:]) : active
    guard next != applied else { return }
    applied = next
    hotkeys?.apply(next)
  }

  private func perform(_ command: MenuCommand) {
    switch command {
    case .capture(let mode): OverlayCoordinator.shared.begin(mode)
    case .settings: openSettings()
    case .fix(let permission): PermissionHelper.shared.guide(permission)
    case .turnOffSystemKeys:
      if !SystemScreenshotKeys.setEnabled(false) { SystemScreenshotKeys.openSettings() }
      SystemStatus.shared.refresh()
    case .repeatLastArea, .openTray, .copyTray: break
    }
  }

  @objc func openSettings() { settingsWindow.show() }

  /// Opening the app again reaches Settings, for a user whose menu bar icon is hidden.
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    openSettings()
    return false
  }

  /// Never shown in an accessory app, but its key equivalents work while a ShowAndAsk window is
  /// key: ⌘, for Settings, ⌘W, ⌘Q, and the Edit keys for text fields.
  private static func mainMenu(target: AppDelegate) -> NSMenu {
    let app = NSMenu()
    let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
    settings.target = target
    app.addItem(settings)
    app.addItem(NSMenuItem(title: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
    app.addItem(NSMenuItem(title: "Quit ShowAndAsk", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    let edit = NSMenu(title: "Edit")
    for (title, action, key) in [
      ("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"),
      ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a"),
    ] {
      edit.addItem(NSMenuItem(title: title, action: action, keyEquivalent: key))
    }
    let main = NSMenu()
    for submenu in [app, edit] {
      let holder = NSMenuItem()
      holder.submenu = submenu
      main.addItem(holder)
    }
    return main
  }
}
