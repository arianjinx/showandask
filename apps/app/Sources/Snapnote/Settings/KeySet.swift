import SnapnoteCore

/// Which global shortcuts Snapnote registers, and the rules a recorded shortcut must pass. SET-2, ONB-4.
enum KeySet {
  /// The set in force. Takeover keys only count once macOS has let go of ⌘⇧3/4/5; until then the
  /// fallback set runs, so Snapnote never fights the system. Section 11.
  static func active(_ settings: AppSettings, systemKeysOn: Bool) -> ShortcutSet {
    settings.useSystemKeys && systemKeysOn ? .fallback : settings.shortcuts
  }

  /// The settings after flipping the Use macOS screenshot keys switch: the whole set changes.
  static func choosing(systemKeys: Bool, in settings: AppSettings) -> AppSettings {
    var next = settings
    next.useSystemKeys = systemKeys
    next.shortcuts = systemKeys ? .takeover : .fallback
    return next
  }

  /// Takeover is chosen but macOS still owns the screenshot keys: the menu and Settings warn. Section 11.
  static func takeoverUnfinished(_ settings: AppSettings, systemKeysOn: Bool) -> Bool {
    settings.useSystemKeys && systemKeysOn
  }

  /// Why a recorded shortcut cannot be saved.
  enum Refusal: Equatable {
    case needsModifier
    case takenBy(ShortcutAction)
  }

  private static let globalModifiers: KeyModifiers = [.command, .option, .control]

  /// Refuses a combo with only Shift or no modifier, and one another Snapnote action already uses.
  static func refusal(for combo: KeyCombo, action: ShortcutAction, in set: ShortcutSet) -> Refusal? {
    guard !combo.modifiers.isDisjoint(with: globalModifiers) else { return .needsModifier }
    let other = ShortcutAction.allCases.first { $0 != action && set.bindings[$0] == combo }
    return other.map(Refusal.takenBy)
  }
}

extension ShortcutAction {
  var title: String {
    switch self {
    case .captureArea: "Capture area"
    case .captureFullScreen: "Capture full screen"
    case .openTray: "Tray"
    case .repeatLastArea: "Repeat last area"
    }
  }

  /// Tray and Repeat last area come in a later release; their keys are kept but do nothing yet.
  var isLater: Bool { self == .openTray || self == .repeatLastArea }
}
