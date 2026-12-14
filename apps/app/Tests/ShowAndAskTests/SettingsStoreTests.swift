import Foundation
import ShowAndAskCore
import Testing

@testable import ShowAndAsk

@MainActor
@Suite struct SettingsStoreSaving {
  @Test func aChangeSurvivesANewStore() throws {
    let defaults = try #require(UserDefaults(suiteName: "showandask.tests.\(UUID().uuidString)"))
    SettingsStore(defaults: defaults).settings.padding = 24
    #expect(SettingsStore(defaults: defaults).settings.padding == 24)
  }
}
