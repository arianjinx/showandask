import Foundation

/// Modifier keys of a shortcut.
public struct KeyModifiers: OptionSet, Hashable, Sendable, Codable {
  public let rawValue: Int
  public init(rawValue: Int) { self.rawValue = rawValue }

  public static let command = KeyModifiers(rawValue: 1 << 0)
  public static let shift = KeyModifiers(rawValue: 1 << 1)
  public static let option = KeyModifiers(rawValue: 1 << 2)
  public static let control = KeyModifiers(rawValue: 1 << 3)

  /// The modifiers in the order macOS menus show them, each with its symbol.
  public static let displayOrder: [(modifier: KeyModifiers, symbol: String)] = [
    (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘"),
  ]
}

/// macOS virtual key codes (ANSI layout) for the keys ShowAndAsk reads or names.
public enum KeyCode {
  public static let a: UInt32 = 0x00
  public static let digit2: UInt32 = 0x13
  public static let digit3: UInt32 = 0x14
  public static let digit4: UInt32 = 0x15
  public static let digit5: UInt32 = 0x17
  public static let p: UInt32 = 0x23
  public static let returnKey: UInt32 = 0x24
  public static let tab: UInt32 = 0x30
  public static let space: UInt32 = 0x31
  public static let delete: UInt32 = 0x33
  public static let escape: UInt32 = 0x35
  public static let enter: UInt32 = 0x4C
  public static let forwardDelete: UInt32 = 0x75
  public static let left: UInt32 = 0x7B
  public static let right: UInt32 = 0x7C
  public static let down: UInt32 = 0x7D
  public static let up: UInt32 = 0x7E

  /// The printed name of each key code, as menus show it.
  static let names: [UInt32: String] = [
    0x00: "A", 0x0B: "B", 0x08: "C", 0x02: "D", 0x0E: "E", 0x03: "F", 0x05: "G", 0x04: "H",
    0x22: "I", 0x26: "J", 0x28: "K", 0x25: "L", 0x2E: "M", 0x2D: "N", 0x1F: "O", 0x23: "P",
    0x0C: "Q", 0x0F: "R", 0x01: "S", 0x11: "T", 0x20: "U", 0x09: "V", 0x0D: "W", 0x07: "X",
    0x10: "Y", 0x06: "Z",
    0x1D: "0", 0x12: "1", 0x13: "2", 0x14: "3", 0x15: "4", 0x17: "5", 0x16: "6", 0x1A: "7",
    0x1C: "8", 0x19: "9",
    0x1B: "-", 0x18: "=", 0x21: "[", 0x1E: "]", 0x2A: "\\", 0x29: ";", 0x27: "'", 0x2B: ",",
    0x2F: ".", 0x2C: "/", 0x32: "`",
    0x24: "↩", 0x30: "⇥", 0x31: "Space", 0x33: "⌫", 0x75: "⌦", 0x35: "⎋",
    0x7B: "←", 0x7C: "→", 0x7D: "↓", 0x7E: "↑", 0x73: "↖", 0x77: "↘", 0x74: "⇞", 0x79: "⇟",
    0x7A: "F1", 0x78: "F2", 0x63: "F3", 0x76: "F4", 0x60: "F5", 0x61: "F6", 0x62: "F7",
    0x64: "F8", 0x65: "F9", 0x6D: "F10", 0x67: "F11", 0x6F: "F12",
  ]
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
  public var display: String {
    let symbols = KeyModifiers.displayOrder.filter { modifiers.contains($0.modifier) }.map(\.symbol)
    let key = KeyCode.names[keyCode] ?? "#\(keyCode)"
    return symbols.joined() + key
  }
}

/// The global actions a shortcut can start. Section 9.
public enum ShortcutAction: String, CaseIterable, Hashable, Sendable, Codable, CodingKeyRepresentable {
  case captureArea, captureFullScreen, openTray, repeatLastArea
}

/// Why a shortcut change was refused. SET-2.
public enum ShortcutConflict: Error, Hashable, Sendable {
  /// The combo already starts another ShowAndAsk action.
  case usedBy(ShortcutAction)
}

/// The global shortcuts in force. SET-2, section 9.
public struct ShortcutSet: Hashable, Sendable, Codable {
  public var bindings: [ShortcutAction: KeyCombo]

  public init(bindings: [ShortcutAction: KeyCombo]) {
    self.bindings = bindings
  }

  /// The action other than `action` that already starts `combo`, if any.
  public func conflict(binding action: ShortcutAction, to combo: KeyCombo) -> ShortcutAction? {
    bindings.first { $0.key != action && $0.value == combo }?.key
  }

  /// Binds `action` to `combo`, or refuses when another action already uses `combo`. SET-2.
  public mutating func bind(_ action: ShortcutAction, to combo: KeyCombo) throws(ShortcutConflict) {
    if let owner = conflict(binding: action, to: combo) { throw .usedBy(owner) }
    bindings[action] = combo
  }

  /// Each capture key with ⌃ added, which saves a PNG instead of copying. A key that already has ⌃,
  /// or whose ⌃ form starts another action, gets none. OUT-4, section 9.
  public var savingBindings: [ShortcutAction: KeyCombo] {
    var saving: [ShortcutAction: KeyCombo] = [:]
    for action in [ShortcutAction.captureArea, .captureFullScreen] {
      guard let combo = bindings[action], !combo.modifiers.contains(.control) else { continue }
      let withControl = KeyCombo(keyCode: combo.keyCode, modifiers: combo.modifiers.union(.control))
      if !bindings.values.contains(withControl) { saving[action] = withControl }
    }
    return saving
  }

  /// ⌘⇧4 area, ⌘⇧3 full screen, ⌘⇧5 tray, ⌥⌘⇧4 repeat last area.
  public static let takeover = ShortcutSet(bindings: [
    .captureArea: KeyCombo(keyCode: KeyCode.digit4, modifiers: [.command, .shift]),
    .captureFullScreen: KeyCombo(keyCode: KeyCode.digit3, modifiers: [.command, .shift]),
    .openTray: KeyCombo(keyCode: KeyCode.digit5, modifiers: [.command, .shift]),
    .repeatLastArea: KeyCombo(keyCode: KeyCode.digit4, modifiers: [.option, .command, .shift]),
  ])
  /// ⌘⇧2 area, ⌥⌘⇧2 full screen, ⌃⌘⇧2 tray.
  public static let fallback = ShortcutSet(bindings: [
    .captureArea: KeyCombo(keyCode: KeyCode.digit2, modifiers: [.command, .shift]),
    .captureFullScreen: KeyCombo(keyCode: KeyCode.digit2, modifiers: [.option, .command, .shift]),
    .openTray: KeyCombo(keyCode: KeyCode.digit2, modifiers: [.control, .command, .shift]),
  ])
}
