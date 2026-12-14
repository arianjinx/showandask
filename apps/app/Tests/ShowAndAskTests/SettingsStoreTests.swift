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

  @Test func aResetKeepsFirstLaunchDoneAndDropsTheRest() throws {
    let suite = "showandask.tests.reset"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = SettingsStore(defaults: defaults)
    store.settings.onboarded = true
    store.settings.padding = 40
    store.settings.offersElementSnapping = false
    store.reset(domain: suite)
    var expected = AppSettings()
    expected.onboarded = true
    #expect(SettingsStore(defaults: defaults).settings == expected)
  }
}
