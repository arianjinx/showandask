import Foundation

/// Modifier keys of a shortcut.
public struct KeyModifiers: OptionSet, Hashable, Sendable, Codable {
  public let rawValue: Int
  public init(rawValue: Int) { self.rawValue = rawValue }

  public static let command = KeyModifiers(rawValue: 1 << 0)
  public static let shift = KeyModifiers(rawValue: 1 << 1)
  public static let option = KeyModifiers(rawValue: 1 << 2)
  public static let control = KeyModifiers(rawValue: 1 << 3)
}

/// A global shortcut: a macOS virtual key code and its modifiers.
public struct KeyCombo: Hashable, Sendable, Codable {
  public var keyCode: UInt32
  public var modifiers: KeyModifiers

  public init(keyCode: UInt32, modifiers: KeyModifiers) {
    self.keyCode = keyCode
    self.modifiers = modifiers
  }

  /// The menu text, such as ⌘⇧4, in macOS order: ⌃⌥⇧⌘ then the key.
  public var display: String { "" }
}

/// The global actions a shortcut can start. Section 9.
public enum ShortcutAction: String, CaseIterable, Hashable, Sendable, Codable {
  case captureArea, captureFullScreen, openTray, repeatLastArea
}

/// The global shortcuts in force. SET-2, section 9.
public struct ShortcutSet: Hashable, Sendable, Codable {
  public var bindings: [ShortcutAction: KeyCombo]

  public init(bindings: [ShortcutAction: KeyCombo]) {
    self.bindings = bindings
  }

  /// ⌘⇧4 area, ⌘⇧3 full screen, ⌘⇧5 tray, ⌥⌘⇧4 repeat last area.
  public static let takeover = ShortcutSet(bindings: [:])
  /// ⌘⇧2 area, ⌥⌘⇧2 full screen, ⌃⌘⇧2 tray.
  public static let fallback = ShortcutSet(bindings: [:])
}
