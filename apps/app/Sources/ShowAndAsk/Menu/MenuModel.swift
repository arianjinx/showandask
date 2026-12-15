import ShowAndAskCore
import ShowAndAskMac

/// What a menu row does when chosen.
enum MenuCommand: Hashable {
  case capture(CaptureMode)
  case repeatLastArea, openTray, copyTray, settings
  case fix(Permission)
  case turnOffSystemKeys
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
    case .globalThenSpace(let combo): combo.display.isEmpty ? "" : "\(combo.display)  Space"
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

/// The header's status word, shown at the menu's right edge. Only Screen Recording counts: without it
/// nothing captures. Accessibility is an extra the overlay and Settings offer, so the menu never nags.
enum MenuStatus: Hashable {
  case ready
  case missing(Permission)

  var word: String {
    switch self {
    case .ready: "Ready"
    case .missing(let permission): "Allow \(permission.name)…"
    }
  }

  var fix: MenuCommand? {
    switch self {
    case .ready: nil
    case .missing(let permission): .fix(permission)
    }
  }
}

/// Everything the status menu shows, as plain values, with menu titles in title case. MENU-2, T1.2, T1.4.
struct MenuModel: Hashable {
  static let appName = "ShowAndAsk"
  static let keysWarning = "Turn Off macOS Screenshot Keys"
  static let keysWarningDetail = "macOS still uses \(KeySet.display(.captureArea, in: .takeover)), so ShowAndAsk uses \(KeySet.display(.captureArea, in: .fallback)) for now"

  var status: MenuStatus
  /// Takeover is chosen but macOS still owns the screenshot keys. Section 11.
  var warnsAboutSystemKeys: Bool
  /// Rows before the footer, in order. `nil` is a separator.
  var rows: [MenuRow?]

  init(settings: AppSettings, active: ShortcutSet, granted: Set<Permission>, systemKeysOn: Bool) {
    status = granted.contains(.screenRecording) ? .ready : .missing(.screenRecording)
    warnsAboutSystemKeys = KeySet.takeoverUnfinished(settings, systemKeysOn: systemKeysOn)
    rows = Self.rows(active)
  }

  private static func rows(_ active: ShortcutSet) -> [MenuRow?] {
    func key(_ action: ShortcutAction) -> MenuShortcut { active.bindings[action].map(MenuShortcut.global) ?? .none }
    let area = active.bindings[.captureArea].map(MenuShortcut.globalThenSpace) ?? .none
    return [
      MenuRow(title: "Capture Area", shortcut: key(.captureArea), command: .capture(.area), isEnabled: true),
      MenuRow(title: "Capture Window or Element", shortcut: area, command: .capture(.window), isEnabled: true),
      MenuRow(title: "Capture Full Screen", shortcut: key(.captureFullScreen), command: .capture(.fullScreen), isEnabled: true),
      MenuRow(title: "Repeat Last Area", shortcut: key(.repeatLastArea), command: .repeatLastArea, isEnabled: false),
      nil,
      MenuRow(title: "Open Tray", shortcut: key(.openTray), command: .openTray, isEnabled: false),
      MenuRow(title: "Copy Tray as One Image", shortcut: .none, command: .copyTray, isEnabled: false),
    ]
  }

  static let settingsRow = MenuRow(title: "Settings…", shortcut: .command(","), command: .settings, isEnabled: true)
}
