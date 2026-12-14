import Carbon.HIToolbox
import ShowAndAskCore
import Testing

@testable import ShowAndAskMac

@MainActor
private final class FakeRegistrar: HotkeyRegistrar {
  var onPress: ((UInt32) -> Void)?
  var refused: Set<KeyCombo> = []
  var registered: [UInt32: KeyCombo] = [:]

  func register(_ combo: KeyCombo, id: UInt32) -> Bool {
    guard !refused.contains(combo) else { return false }
    registered[id] = combo
    return true
  }

  func unregisterAll() { registered.removeAll() }
}

@MainActor
@Suite struct Hotkeys {
  @Test func applyReplacesTheWholeSetAndReportsRefusedKeys() {
    let registrar = FakeRegistrar()
    let center = HotkeyCenter(registrar: registrar) { _, _ in }
    #expect(center.apply(.takeover).isEmpty)
    #expect(Set(registrar.registered.values)
      == Set(ShortcutSet.takeover.bindings.values).union(ShortcutSet.takeover.savingBindings.values))

    registrar.refused = [ShortcutSet.fallback.bindings[.openTray]!, ShortcutSet.fallback.bindings[.captureArea]!]
    #expect(center.apply(.fallback) == [.captureArea, .openTray])
    #expect(Set(registrar.registered.values) == [
      ShortcutSet.fallback.bindings[.captureFullScreen]!, ShortcutSet.fallback.savingBindings[.captureFullScreen]!,
    ])
  }

  @Test func aPressStartsItsAction() {
    let registrar = FakeRegistrar()
    var started: [String] = []
    let center = HotkeyCenter(registrar: registrar) { started.append("\($0)\($1 ? " saves" : "")") }
    center.apply(.takeover)
    func press(_ combo: KeyCombo) { registrar.onPress?(registrar.registered.first { $0.value == combo }!.key) }
    press(ShortcutSet.takeover.bindings[.captureFullScreen]!)
    press(ShortcutSet.takeover.savingBindings[.captureArea]!)
    registrar.onPress?(999)
    #expect(started == ["captureFullScreen", "captureArea saves"])
  }

  @Test func modifiersMapToCarbonFlags() {
    #expect(carbonModifiers([]) == 0)
    #expect(carbonModifiers([.command, .shift]) == UInt32(cmdKey | shiftKey))
    #expect(carbonModifiers([.control, .option]) == UInt32(controlKey | optionKey))
  }
}
