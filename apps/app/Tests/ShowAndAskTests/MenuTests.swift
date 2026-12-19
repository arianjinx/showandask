import ShowAndAskCore
import ShowAndAskMac
import Testing

@testable import ShowAndAsk

@MainActor
struct Menu {
  static let handBuilt = ShortcutSet(bindings: [
    .captureArea: KeyCombo(keyCode: 0, modifiers: [.command, .option]),
    .captureFullScreen: KeyCombo(keyCode: 1, modifiers: [.control, .command]),
    .openTray: KeyCombo(keyCode: 2, modifiers: [.option, .shift, .command]),
    .repeatLastArea: KeyCombo(keyCode: 3, modifiers: [.control, .option]),
  ])

  static func model(
    _ active: ShortcutSet = handBuilt, settings: AppSettings = AppSettings(),
    granted: Set<Permission> = Set(Permission.allCases), systemKeysOn: Bool = false
  ) -> MenuModel {
    MenuModel(settings: settings, active: active, granted: granted, systemKeysOn: systemKeysOn)
  }

  @Test func listsEveryItemWithItsShortcut() {
    for set in [ShortcutSet.takeover, .fallback, Self.handBuilt] {
      let rows = Self.model(set).rows.compactMap { $0 }
      func key(_ action: ShortcutAction) -> String { set.bindings[action]?.display ?? "" }
      let area = key(.captureArea)
      let expected: [(String, String)] = [
        ("Capture Area", area),
        ("Capture Window or Element", area.isEmpty ? "" : "\(area)  Space"),
        ("Capture Full Screen", key(.captureFullScreen)),
        ("Repeat Last Area", key(.repeatLastArea)),
        ("Open Tray", key(.openTray)),
        ("Copy Tray as One Image", ""),
      ]
      #expect(rows.map(\.title) == expected.map(\.0))
      #expect(rows.map(\.shortcut.text) == expected.map(\.1))
    }
    let shown = Self.model().rows.compactMap { $0?.shortcut.text }
    for combo in Self.handBuilt.bindings.values {
      #expect(shown.contains(combo.display))
    }
    #expect(MenuModel.settingsRow.title == "Settings…")
    #expect(MenuModel.settingsRow.shortcut.text == "⌘,")
  }

  @Test func theSeparatorFollowsRepeatLastArea() throws {
    let rows = Self.model().rows
    let at = try #require(rows.firstIndex(where: { $0 == nil }))
    try #require(at > 0)
    #expect(rows[at - 1]?.title == "Repeat Last Area")
  }

  @Test func laterItemsAreShownDisabled() {
    let rows = Self.model().rows.compactMap { $0 }
    let enabled = rows.filter(\.isEnabled).map(\.title)
    #expect(enabled == ["Capture Area", "Capture Window or Element", "Capture Full Screen"])
    #expect(rows.first { $0.title == "Capture Window or Element" }?.command == .capture(.window))
  }

  @Test func headerAsksOnlyForScreenRecording() {
    #expect(Self.model().status == .ready)
    #expect(Self.model().status.word == "Ready")
    let noAccessibility = Self.model(granted: [.screenRecording]).status
    #expect(noAccessibility == .ready)
    #expect(noAccessibility.fix == nil)
    let nothing = Self.model(granted: []).status
    #expect(nothing == .missing(.screenRecording))
    #expect(nothing.word == "Allow Screen & System Audio Recording…")
    #expect(nothing.fix == .fix(.screenRecording))
  }

  @Test func warnsWhenTakeoverWaitsOnTheSystemKeys() {
    let takeover = KeySet.choosing(systemKeys: true, in: AppSettings())
    #expect(Self.model(settings: takeover, systemKeysOn: true).warnsAboutSystemKeys)
    #expect(Self.model(settings: takeover, systemKeysOn: false).warnsAboutSystemKeys == false)
    #expect(Self.model(settings: AppSettings(), systemKeysOn: true).warnsAboutSystemKeys == false)
  }
}
