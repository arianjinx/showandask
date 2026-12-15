import ShowAndAskCore
import Testing

@testable import ShowAndAsk

@MainActor
struct KeySetRules {
  static let custom = ShortcutSet(bindings: [.captureArea: KeyCombo(keyCode: 21, modifiers: [.command, .option])])

  static func settings(useSystemKeys: Bool) -> AppSettings {
    var settings = AppSettings()
    settings.useSystemKeys = useSystemKeys
    settings.shortcuts = custom
    return settings
  }

  @Test func takeoverRunsOnlyOnceTheSystemKeysAreOff() {
    #expect(KeySet.active(Self.settings(useSystemKeys: true), systemKeysOn: false) == Self.custom)
    #expect(KeySet.active(Self.settings(useSystemKeys: true), systemKeysOn: true) == .fallback)
  }

  @Test func withoutTakeoverTheSavedSetRuns() {
    #expect(KeySet.active(Self.settings(useSystemKeys: false), systemKeysOn: true) == Self.custom)
    #expect(KeySet.active(Self.settings(useSystemKeys: false), systemKeysOn: false) == Self.custom)
    #expect(KeySet.active(AppSettings(), systemKeysOn: true) == .fallback)
  }

  @Test func theSwitchFlipsTheWholeSet() {
    let on = KeySet.choosing(systemKeys: true, in: Self.settings(useSystemKeys: false))
    #expect(on.useSystemKeys && on.shortcuts == .takeover)
    let off = KeySet.choosing(systemKeys: false, in: on)
    #expect(off.useSystemKeys == false && off.shortcuts == .fallback)
  }

  @Test func takeoverIsUnfinishedWhileTheSystemKeysAreOn() {
    #expect(KeySet.takeoverUnfinished(Self.settings(useSystemKeys: true), systemKeysOn: true))
    #expect(KeySet.takeoverUnfinished(Self.settings(useSystemKeys: true), systemKeysOn: false) == false)
    #expect(KeySet.takeoverUnfinished(Self.settings(useSystemKeys: false), systemKeysOn: true) == false)
  }

  @Test func aRecordedKeyNeedsAModifierAndNoOtherActionsKey() {
    let set = ShortcutSet(bindings: [
      .captureArea: KeyCombo(keyCode: 21, modifiers: [.command, .shift]),
      .captureFullScreen: KeyCombo(keyCode: 20, modifiers: [.command, .shift]),
    ])
    let area = KeyCombo(keyCode: 21, modifiers: [.command, .shift])
    #expect(KeySet.refusal(for: area, action: .captureFullScreen, in: set) == .takenBy(.captureArea))
    #expect(KeySet.refusal(for: area, action: .captureArea, in: set) == nil)
    #expect(KeySet.refusal(for: KeyCombo(keyCode: 14, modifiers: [.shift]), action: .captureArea, in: set) == .needsModifier)
    #expect(KeySet.refusal(for: KeyCombo(keyCode: 14, modifiers: []), action: .captureArea, in: set) == .needsModifier)
    #expect(KeySet.refusal(for: KeyCombo(keyCode: 14, modifiers: [.control, .option]), action: .openTray, in: set) == nil)
  }
}
