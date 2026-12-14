import Foundation
import Observation
import ShowAndAskCore

/// The one owner of the user's settings. Saves the whole value under one UserDefaults key on every
/// change, so a crash never leaves half a change. SET-1, "every setting persists across relaunch".
@Observable
final class SettingsStore {
  static let shared = SettingsStore()
  static let key = "settings"

  private let defaults: UserDefaults

  var settings: AppSettings {
    didSet {
      guard settings != oldValue, let data = try? JSONEncoder().encode(settings) else { return }
      defaults.set(data, forKey: Self.key)
    }
  }

  /// Settings › Reset to Defaults…: every saved value goes, except the menu bar spot and the login
  /// record. First launch stays done, so the welcome window does not come back.
  func reset(domain: String = Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName) {
    ResetToDefaults.run(defaults, domain: domain)
    var fresh = AppSettings()
    fresh.onboarded = true
    fresh.launchAtLogin = settings.launchAtLogin
    settings = fresh
    if let data = try? JSONEncoder().encode(fresh) { defaults.set(data, forKey: Self.key) }
  }

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    if let data = defaults.data(forKey: Self.key), let saved = try? JSONDecoder().decode(AppSettings.self, from: data) {
      settings = saved
    } else {
      settings = AppSettings()
    }
  }
}
