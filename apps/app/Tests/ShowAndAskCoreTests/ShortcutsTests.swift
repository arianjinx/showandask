import ShowAndAskCore
import Testing

struct Shortcuts {
  private func combo(_ keyCode: UInt32, _ modifiers: KeyModifiers) -> KeyCombo {
    KeyCombo(keyCode: keyCode, modifiers: modifiers)
  }

  @Test func takeoverAndFallbackMatchSection9() {
    let takeover = ShortcutSet.takeover.bindings.mapValues(\.display)
    #expect(takeover == [
      .captureArea: "⇧⌘4", .captureFullScreen: "⇧⌘3", .openTray: "⇧⌘5", .repeatLastArea: "⌥⇧⌘4",
    ])
    let fallback = ShortcutSet.fallback.bindings.mapValues(\.display)
    #expect(fallback == [.captureArea: "⇧⌘2", .captureFullScreen: "⌥⇧⌘2", .openTray: "⌃⇧⌘2"])
    #expect(ShortcutSet.takeover.bindings[.captureArea] == combo(0x15, [.command, .shift]))
    #expect(ShortcutSet.fallback.bindings[.captureArea] == combo(0x13, [.command, .shift]))
  }

  @Test func controlAddedToACaptureKeySavesUnlessAnotherActionHasThatKey() throws {
    #expect(ShortcutSet.takeover.savingBindings.mapValues(\.display) == [
      .captureArea: "⌃⇧⌘4", .captureFullScreen: "⌃⇧⌘3",
    ])
    #expect(ShortcutSet.fallback.savingBindings.mapValues(\.display) == [.captureFullScreen: "⌃⌥⇧⌘2"])
    var set = ShortcutSet.takeover
    try set.bind(.captureArea, to: combo(KeyCode.digit4, [.control, .option]))
    #expect(set.savingBindings[.captureArea] == nil)
  }

  @Test func aConflictIsRefused() throws {
    var set = ShortcutSet.fallback
    let fullScreenKey = combo(KeyCode.digit2, [.option, .command, .shift])
    #expect(throws: ShortcutConflict.usedBy(.captureFullScreen)) {
      try set.bind(.captureArea, to: fullScreenKey)
    }
    #expect(set == .fallback)

    let free = combo(KeyCode.digit4, [.option, .command, .shift])
    #expect(throws: Never.self) { try set.bind(.repeatLastArea, to: free) }
    #expect(set.bindings[.repeatLastArea] == free)

    let area = try #require(set.bindings[.captureArea])
    #expect(throws: Never.self) { try set.bind(.captureArea, to: area) }
  }

  @Test func displayUsesMacOrder() {
    let everyModifier: KeyModifiers = [.command, .shift, .option, .control]
    #expect(combo(KeyCode.digit4, everyModifier).display == "⌃⌥⇧⌘4")
    #expect(combo(0x00, [.command, .control]).display == "⌃⌘A")
    #expect(combo(0x31, [.option]).display == "⌥Space")
    #expect(combo(0x7A, []).display == "F1")
    #expect(combo(KeyCode.digit5, [.shift, .command]).display == "⇧⌘5")
  }
}
