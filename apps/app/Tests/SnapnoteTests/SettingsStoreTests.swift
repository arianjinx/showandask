import Foundation
import SnapnoteCore
import Testing

@testable import Snapnote

@MainActor
@Suite struct SettingsStoreSaving {
  @Test func aChangeSurvivesANewStore() throws {
    let defaults = try #require(UserDefaults(suiteName: "snapnote.tests.\(UUID().uuidString)"))
    SettingsStore(defaults: defaults).settings.padding = 24
    #expect(SettingsStore(defaults: defaults).settings.padding == 24)
  }
}
