import Foundation
import ShowAndAskCore
import Testing

@testable import ShowAndAsk

@MainActor
@Suite struct SettingsStoreSaving {
  @Test func aChangeSurvivesANewStore() throws {
    let suite = "showandask.tests"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
    defer { defaults.removePersistentDomain(forName: suite) }
    SettingsStore(defaults: defaults).settings.padding = 24
    #expect(SettingsStore(defaults: defaults).settings.padding == 24)
  }
}
