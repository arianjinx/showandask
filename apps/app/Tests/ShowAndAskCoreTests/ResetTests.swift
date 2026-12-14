import Foundation
import ShowAndAskCore
import Testing

@Test func `a reset leaves only the menu bar spot and the login record`() throws {
  let domain = "me.arianpradana.showandask.reset-test"
  let defaults = try #require(UserDefaults(suiteName: domain))
  defer { defaults.removePersistentDomain(forName: domain) }
  defaults.setPersistentDomain([
    "settings": Data("{\"padding\": 30}".utf8), "settingsPane": "output",
    "NSStatusItem Preferred Position showandask": 280.0, "loginItemConfigured": true,
  ], forName: domain)

  ResetToDefaults.run(defaults, domain: domain)

  let left = try #require(defaults.persistentDomain(forName: domain))
  #expect(left.keys.sorted() == ["NSStatusItem Preferred Position showandask", "loginItemConfigured"])
}
