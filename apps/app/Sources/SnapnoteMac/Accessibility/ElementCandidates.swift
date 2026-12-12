import CoreGraphics
import Foundation
import SnapnoteCore

/// Accessibility element frames of the window under a point, read off the main thread with limits. CAP-3, CAP-9.
public enum ElementCandidates {
  public struct Limits: Sendable {
    public var depth = 12
    public var count = 2000
    public var perCallTimeout = 0.05

    public init() {}
  }

  /// The elements of the frontmost window under `point` (global Quartz points) on `display`, ids from
  /// `firstID`, each linked to its parent. Sets AXManualAccessibility on Electron apps first. Returns []
  /// without Accessibility permission or when the target app does not answer in time.
  public static func prefetch(at point: CGPoint, display: DisplayInfo, firstID: Int, limits: Limits = Limits()) async -> [Candidate] {
    []
  }
}
