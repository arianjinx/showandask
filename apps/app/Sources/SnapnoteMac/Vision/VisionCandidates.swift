import CoreGraphics
import Foundation
import SnapnoteCore

/// Rectangles Vision finds on a frozen display, as candidates in display-local points. CAP-3.
public enum VisionCandidates {
  public static func rectangles(in frozen: FrozenDisplay, firstID: Int) async -> [Candidate] {
    []
  }
}
