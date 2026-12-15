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
struct Hotkeys {
  @Test func applyReplacesTheWholeSetAndReportsRefusedKeys() throws {
    let registrar = FakeRegistrar()
    let center = HotkeyCenter(registrar: registrar) { _, _ in }
    #expect(center.apply(.takeover).isEmpty)
    #expect(Set(registrar.registered.values)
      == Set(ShortcutSet.takeover.bindings.values).union(ShortcutSet.takeover.savingBindings.values))

    let fallback = ShortcutSet.fallback
    let tray = try #require(fallback.bindings[.openTray])
    let area = try #require(fallback.bindings[.captureArea])
    registrar.refused = [tray, area]
    #expect(center.apply(.fallback) == [.captureArea, .openTray])
    let fullScreen = try #require(fallback.bindings[.captureFullScreen])
    let savingFullScreen = try #require(fallback.savingBindings[.captureFullScreen])
    #expect(Set(registrar.registered.values) == [fullScreen, savingFullScreen])
  }

  @Test func aPressStartsItsAction() throws {
    let registrar = FakeRegistrar()
    var started: [String] = []
    let center = HotkeyCenter(registrar: registrar) { started.append("\($0)\($1 ? " saves" : "")") }
    center.apply(.takeover)
    func press(_ binding: KeyCombo?) throws {
      let combo = try #require(binding)
      let id = try #require(registrar.registered.first(where: { $0.value == combo })?.key)
      registrar.onPress?(id)
    }
    try press(ShortcutSet.takeover.bindings[.captureFullScreen])
    try press(ShortcutSet.takeover.savingBindings[.captureArea])
    registrar.onPress?(999)
    #expect(started == ["captureFullScreen", "captureArea saves"])
  }

  @Test func modifiersMapToCarbonFlags() {
    #expect(carbonModifiers([]) == 0)
    #expect(carbonModifiers([.command, .shift]) == UInt32(cmdKey | shiftKey))
    #expect(carbonModifiers([.control, .option]) == UInt32(controlKey | optionKey))
  }
}
