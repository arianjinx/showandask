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
  public var checkForUpdates = true

  public init() {}

  public static let paddingRange = 0.0...64.0
}
