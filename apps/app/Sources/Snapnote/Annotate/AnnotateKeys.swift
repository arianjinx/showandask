import AppKit
import SnapnoteCore

/// Which part of the annotate view takes the keyboard. PRM-2.
enum AnnotateFocus: Hashable, Sendable {
  case canvas, prompt

  var other: AnnotateFocus { self == .canvas ? .prompt : .canvas }
}

/// One key press, reduced to what annotate mode cares about.
struct KeyPress: Hashable, Sendable {
  enum Key: Hashable, Sendable {
    case character(Character)
    case returnKey, escape, tab, delete
  }

  var key: Key
  var modifiers: KeyModifiers

  init(_ key: Key, modifiers: KeyModifiers = []) {
    self.key = key
    self.modifiers = modifiers
  }

  private static let keyCodes: [UInt16: Key] = [
    36: .returnKey, 76: .returnKey, 53: .escape, 48: .tab, 51: .delete, 117: .delete,
  ]

  init?(event: NSEvent) {
    var modifiers: KeyModifiers = []
    let flags = event.modifierFlags
    if flags.contains(.command) { modifiers.insert(.command) }
    if flags.contains(.shift) { modifiers.insert(.shift) }
    if flags.contains(.option) { modifiers.insert(.option) }
    if flags.contains(.control) { modifiers.insert(.control) }
    if let key = Self.keyCodes[event.keyCode] {
      self.init(key, modifiers: modifiers)
    } else if let character = event.charactersIgnoringModifiers?.lowercased().first {
      self.init(.character(character), modifiers: modifiers)
    } else {
      return nil
    }
  }
}

/// What a key press does in annotate mode. `passThrough` leaves the key to the focused control,
/// so letters type into the prompt. Section 9 "In annotate".
enum AnnotateAction: Hashable, Sendable {
  case copy, cancel, newLine, switchFocus
  case pickTool(Tool)
  case cycleColor, undo, redo, deleteSelection
  case passThrough
}

/// The annotate key map, as a pure function. ANN-2, PRM-2, PRM-3.
enum AnnotateKeys {
  private static let colorKey: Character = "c"
  private static let undoKey: Character = "z"

  static func action(for press: KeyPress, promptFocused: Bool) -> AnnotateAction {
    let mods = press.modifiers
    switch press.key {
    case .escape:
      return .cancel
    case .returnKey:
      if mods.contains(.shift) { return promptFocused ? .newLine : .passThrough }
      return mods.contains(.option) ? .passThrough : .copy
    case .tab:
      return mods.isDisjoint(with: [.command, .option, .control]) ? .switchFocus : .passThrough
    case .delete:
      return promptFocused || !mods.isEmpty ? .passThrough : .deleteSelection
    case .character(let character):
      return characterAction(character, modifiers: mods, promptFocused: promptFocused)
    }
  }

  private static func characterAction(_ character: Character, modifiers: KeyModifiers, promptFocused: Bool) -> AnnotateAction {
    if modifiers.contains(.command) {
      guard character == undoKey, modifiers.isDisjoint(with: [.option, .control]) else { return .passThrough }
      return modifiers.contains(.shift) ? .redo : .undo
    }
    guard !promptFocused, modifiers.isEmpty else { return .passThrough }
    if character == colorKey { return .cycleColor }
    return Tool(key: character).map(AnnotateAction.pickTool) ?? .passThrough
  }
}
