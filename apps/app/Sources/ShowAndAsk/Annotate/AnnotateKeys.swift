import AppKit
import ShowAndAskCore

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
    /// An arrow key, named by the edge it points to.
    case arrow(Edge)
  }

  var key: Key
  var modifiers: KeyModifiers

  init(_ key: Key, modifiers: KeyModifiers = []) {
    self.key = key
    self.modifiers = modifiers
  }

  private static let keyCodes: [UInt32: Key] = [
    KeyCode.returnKey: .returnKey, KeyCode.enter: .returnKey, KeyCode.escape: .escape, KeyCode.tab: .tab,
    KeyCode.delete: .delete, KeyCode.forwardDelete: .delete,
    KeyCode.left: .arrow(.left), KeyCode.right: .arrow(.right), KeyCode.up: .arrow(.top), KeyCode.down: .arrow(.bottom),
  ]

  init?(event: NSEvent) {
    let modifiers = KeyModifiers(event.modifierFlags)
    if let key = Self.keyCodes[UInt32(event.keyCode)] {
      self.init(key, modifiers: modifiers)
    } else if let character = event.charactersIgnoringModifiers?.lowercased().first {
      self.init(.character(character), modifiers: modifiers)
    } else {
      return nil
    }
  }
}

extension KeyPress {
  /// The `KeyCombo` a recorder saves for this key press. SET-2.
  static func combo(keyCode: UInt16, flags: NSEvent.ModifierFlags) -> KeyCombo {
    KeyCombo(keyCode: UInt32(keyCode), modifiers: KeyModifiers(flags))
  }
}

extension KeyModifiers {
  init(_ flags: NSEvent.ModifierFlags) {
    let pairs: [(NSEvent.ModifierFlags, KeyModifiers)] = [(.command, .command), (.shift, .shift), (.option, .option), (.control, .control)]
    self = KeyModifiers(pairs.filter { flags.contains($0.0) }.map(\.1))
  }
}

/// What a key press does in annotate mode. `passThrough` leaves the key to the focused control,
/// so letters type into the prompt. Section 9 "In annotate".
enum AnnotateAction: Hashable, Sendable {
  case copy, cancel, newLine, switchFocus
  case pickTool(Tool)
  case cycleColor, undo, redo, deleteSelection
  /// Moves the selection's active edge on that axis toward `toward`, 10 pt with ⇧. SEL-4, ANN-6.
  case nudge(toward: Edge, big: Bool)
  case passThrough
}

/// The annotate key map, as a pure function. ANN-2, PRM-2, PRM-3, SEL-4.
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
    case .arrow(let edge):
      guard !promptFocused, mods.isDisjoint(with: [.command, .option, .control]) else { return .passThrough }
      return .nudge(toward: edge, big: mods.contains(.shift))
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
