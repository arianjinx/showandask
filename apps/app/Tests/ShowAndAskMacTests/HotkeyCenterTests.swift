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
    let center = HotkeyCenter(registrar: registrar) { _ in }
    #expect(center.apply(.takeover).isEmpty)
    #expect(Set(registrar.registered.values) == Set(ShortcutSet.takeover.bindings.values))

    registrar.refused = [ShortcutSet.fallback.bindings[.openTray]!]
    #expect(center.apply(.fallback) == [.openTray])
    #expect(Set(registrar.registered.values) == [
      ShortcutSet.fallback.bindings[.captureArea]!, ShortcutSet.fallback.bindings[.captureFullScreen]!,
    ])
  }

  @Test func aPressStartsItsAction() {
    let registrar = FakeRegistrar()
    var started: [ShortcutAction] = []
    let center = HotkeyCenter(registrar: registrar) { started.append($0) }
    center.apply(.takeover)
    let fullScreen = ShortcutSet.takeover.bindings[.captureFullScreen]!
    let id = registrar.registered.first { $0.value == fullScreen }!.key
    registrar.onPress?(id)
    registrar.onPress?(999)
    #expect(started == [.captureFullScreen])
  }

  @Test func modifiersMapToCarbonFlags() {
    #expect(carbonModifiers([]) == 0)
    #expect(carbonModifiers([.command, .shift]) == UInt32(cmdKey | shiftKey))
    #expect(carbonModifiers([.control, .option]) == UInt32(controlKey | optionKey))
  }
}
