import Foundation

/// The scale an image is exported at. SET-3.
public enum ExportScale: Int, CaseIterable, Hashable, Sendable, Codable {
  case x1 = 1, x2 = 2
}

/// Every user setting, saved as one value. SET-1 to SET-5. A missing key decodes to its default,
/// so adding a setting never loses the others.
public struct AppSettings: Hashable, Sendable, Codable {
  public var onboarded = false
  public var useSystemKeys = false
  public var shortcuts = ShortcutSet.fallback
  public var burnPrompt = true
  public var copyPromptText = true
  public var savePNG = false
  public var exportScale = ExportScale.x2
  public var padding = 16.0
  public var edgeSnapping = true
  public var launchAtLogin = true
  /// The overlay offers Accessibility until the user has been asked once; after that only Settings asks.
  public var offersElementSnapping = true

  public init() {}

  public static let paddingRange = 0.0...64.0

  enum CodingKeys: String, CodingKey {
    case onboarded, useSystemKeys, shortcuts, burnPrompt, copyPromptText, savePNG, exportScale
    case padding, edgeSnapping, launchAtLogin, offersElementSnapping
  }

  /// Decodes each key on its own: a missing or unreadable key keeps its default, so one bad
  /// value never resets the rest.
  public init(from decoder: any Decoder) throws {
    self.init()
    let container = try decoder.container(keyedBy: CodingKeys.self)
    func read<Value: Decodable>(_ key: CodingKeys, into value: inout Value) {
      if let decoded = try? container.decodeIfPresent(Value.self, forKey: key) { value = decoded }
    }
    read(.onboarded, into: &onboarded)
    read(.useSystemKeys, into: &useSystemKeys)
    read(.shortcuts, into: &shortcuts)
    read(.burnPrompt, into: &burnPrompt)
    read(.copyPromptText, into: &copyPromptText)
    read(.savePNG, into: &savePNG)
    read(.exportScale, into: &exportScale)
    read(.padding, into: &padding)
    read(.edgeSnapping, into: &edgeSnapping)
    read(.launchAtLogin, into: &launchAtLogin)
    read(.offersElementSnapping, into: &offersElementSnapping)
    padding = min(max(padding, Self.paddingRange.lowerBound), Self.paddingRange.upperBound)
  }
}
