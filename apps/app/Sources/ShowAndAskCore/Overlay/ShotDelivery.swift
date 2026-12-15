import Foundation

/// Where a finished shot goes. ⌃ held with the capture key saves a PNG instead of copying, and the
/// Save a PNG file too setting saves one beside every copy. OUT-4, SET-3.
public enum ShotDelivery: Hashable, Sendable {
  case copy, copyAndSave, save

  public init(savesOnly: Bool, settings: AppSettings) {
    self = if savesOnly { .save } else if settings.savePNG { .copyAndSave } else { .copy }
  }

  public var copies: Bool { self != .save }
  public var saves: Bool { self != .copy }
}
