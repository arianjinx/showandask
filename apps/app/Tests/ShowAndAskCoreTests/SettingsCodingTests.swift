import Foundation
import ShowAndAskCore
import Testing

@Suite struct SettingsCoding {
  @Test func roundTrips() throws {
    var settings = AppSettings()
    settings.onboarded = true
    settings.useSystemKeys = true
    settings.shortcuts = .takeover
    settings.burnPrompt = false
    settings.copyPromptText = false
    settings.savePNG = true
    settings.exportScale = .x1
    settings.padding = 24
    settings.edgeSnapping = false
    settings.launchAtLogin = false
    settings.offersElementSnapping = false

    let data = try JSONEncoder().encode(settings)
    #expect(try JSONDecoder().decode(AppSettings.self, from: data) == settings)
  }

  @Test func missingKeysTakeDefaults() throws {
    let empty = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
    #expect(empty == AppSettings())

    let partial = Data(#"{"padding": 8, "savePNG": true, "exportScale": 3}"#.utf8)
    let decoded = try JSONDecoder().decode(AppSettings.self, from: partial)
    var expected = AppSettings()
    expected.padding = 8
    expected.savePNG = true
    #expect(decoded == expected)
  }

  @Test func paddingIsClampedToItsRange() throws {
    let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"padding": 500}"#.utf8))
    #expect(decoded.padding == AppSettings.paddingRange.upperBound)
  }
}
