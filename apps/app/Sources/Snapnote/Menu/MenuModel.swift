import SnapnoteCore
import SnapnoteMac

/// What a menu row does when chosen.
enum MenuCommand: Hashable {
  case capture(CaptureMode)
  case repeatLastArea, openTray, copyTray, settings
  case fix(Permission)
  case openKeyboardShortcuts
}

/// The shortcut text a row shows. Global keys come from the active set, so a recorded key shows at once.
enum MenuShortcut: Hashable {
  case none
  case global(KeyCombo)
  /// The area key, then Space inside the overlay: window or element mode. Section 9.
  case globalThenSpace(KeyCombo)
  /// A ⌘ key that works while the menu is open, such as ⌘, for Settings.
  case command(String)

  var text: String {
    switch self {
    case .none: ""
    case .global(let combo): combo.display
    case .globalThenSpace(let combo): combo.display.isEmpty ? "" : "\(combo.display), then Space"
    case .command(let key): "⌘" + key
    }
  }
}

struct MenuRow: Hashable {
  var title: String
  var shortcut: MenuShortcut
  var command: MenuCommand
  var isEnabled: Bool
}

/// The header's status word. Screen Recording comes first: without it nothing captures.
enum MenuStatus: Hashable {
  case ready
  case missing(Permission)

  var word: String {
    switch self {
    case .ready: "Ready"
    case .missing(.screenRecording): "Needs Screen Recording"
    case .missing(.accessibility): "Needs Accessibility"
    }
  }

  var fix: MenuCommand? {
    switch self {
    case .ready: nil
    case .missing(let permission): .fix(permission)
    }
  }
}

/// Everything the status menu shows, as plain values. MENU-2, T1.2, T1.4.
struct MenuModel: Hashable {
  static let appName = "Snapnote"
  static let keysWarning = "macOS screenshot keys are still on"
  static let keysWarningDetail = "Untick them in Keyboard Shortcuts to use \(KeySet.display(.captureArea, in: .takeover))"

  var status: MenuStatus
  /// Takeover is chosen but macOS still owns the screenshot keys. Section 11.
  var warnsAboutSystemKeys: Bool
  /// Rows before the footer, in order. `nil` is a separator.
  var rows: [MenuRow?]

  init(settings: AppSettings, active: ShortcutSet, granted: Set<Permission>, systemKeysOn: Bool) {
    let missing = [Permission.screenRecording, .accessibility].first { !granted.contains($0) }
    status = missing.map(MenuStatus.missing) ?? .ready
    warnsAboutSystemKeys = KeySet.takeoverUnfinished(settings, systemKeysOn: systemKeysOn)
    rows = Self.rows(active)
  }

  private static func rows(_ active: ShortcutSet) -> [MenuRow?] {
    func key(_ action: ShortcutAction) -> MenuShortcut { active.bindings[action].map(MenuShortcut.global) ?? .none }
    let area = active.bindings[.captureArea].map(MenuShortcut.globalThenSpace) ?? .none
    return [
      MenuRow(title: ShortcutAction.captureArea.title, shortcut: key(.captureArea), command: .capture(.area), isEnabled: true),
      MenuRow(title: "Capture window or element", shortcut: area, command: .capture(.window), isEnabled: true),
      MenuRow(title: ShortcutAction.captureFullScreen.title, shortcut: key(.captureFullScreen), command: .capture(.fullScreen), isEnabled: true),
      nil,
      MenuRow(title: ShortcutAction.repeatLastArea.title, shortcut: key(.repeatLastArea), command: .repeatLastArea, isEnabled: false),
      MenuRow(title: ShortcutAction.openTray.title, shortcut: key(.openTray), command: .openTray, isEnabled: false),
      MenuRow(title: "Copy tray as one image", shortcut: .none, command: .copyTray, isEnabled: false),
    ]
  }

  static let settingsRow = MenuRow(title: "Settings…", shortcut: .command(","), command: .settings, isEnabled: true)
}
