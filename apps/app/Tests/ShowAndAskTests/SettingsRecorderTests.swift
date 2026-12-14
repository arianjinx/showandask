import AppKit
import ShowAndAskCore
import Testing

@testable import ShowAndAsk

@MainActor
@Suite struct SettingsRecorder {
  @Test func aKeyPressBecomesACombo() {
    let combo = KeyPress.combo(keyCode: 21, flags: [.command, .shift, .capsLock])
    #expect(combo == KeyCombo(keyCode: 21, modifiers: [.command, .shift]))
    #expect(KeyPress.combo(keyCode: 19, flags: [.control, .option]).modifiers == [.control, .option])
  }

  @Test func everyActionHasAPane() {
    #expect(SettingsPane.allCases.map(\.title) == ["General", "Shortcuts", "Capture & snapping", "Output"])
    #expect(Set(ShortcutAction.allCases.map(\.title)).count == ShortcutAction.allCases.count)
  }
}
