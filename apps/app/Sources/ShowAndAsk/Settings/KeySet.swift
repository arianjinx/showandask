import ShowAndAskCore

/// Which global shortcuts ShowAndAsk registers, and the rules a recorded shortcut must pass. SET-2, ONB-4.
enum KeySet {
  /// The set in force. Takeover keys only count once macOS has let go of the screenshot keys; until then the
  /// fallback set runs, so ShowAndAsk never fights the system. Section 11.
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

  /// The text of `action`'s key in `set`, in the order the menu shows it, such as ⇧⌘4.
  static func display(_ action: ShortcutAction, in set: ShortcutSet) -> String {
    set.bindings[action]?.display ?? ""
  }

  /// The macOS screenshot keys ShowAndAsk takes over, such as "⇧⌘3, ⇧⌘4 and ⇧⌘5".
  static var screenshotKeys: String {
    let keys = [ShortcutAction.captureFullScreen, .captureArea, .openTray].map { display($0, in: .takeover) }
    return "\(keys[0]), \(keys[1]) and \(keys[2])"
  }

  /// Why a recorded shortcut cannot be saved.
  enum Refusal: Equatable {
    case needsModifier
    case takenBy(ShortcutAction)
  }

  private static let globalModifiers: KeyModifiers = [.command, .option, .control]

  /// Refuses a combo with only Shift or no modifier, and one another ShowAndAsk action already uses.
  static func refusal(for combo: KeyCombo, action: ShortcutAction, in set: ShortcutSet) -> Refusal? {
    guard !combo.modifiers.isDisjoint(with: globalModifiers) else { return .needsModifier }
    return set.conflict(binding: action, to: combo).map(Refusal.takenBy)
  }
}

extension ShortcutAction {
  var title: String {
    switch self {
    case .captureArea: "Capture area"
    case .captureFullScreen: "Capture full screen"
    case .openTray: "Open tray"
    case .repeatLastArea: "Repeat last area"
    }
  }

  /// Not built yet: the key is kept but registers nothing.
  var isLater: Bool { self == .openTray || self == .repeatLastArea }
}
