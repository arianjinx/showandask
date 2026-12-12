import Foundation

/// Where a snapping candidate came from. CAP-3.
public enum CandidateSource: String, Hashable, Sendable, Codable {
  case window, element, vision
}

/// A rectangle the cursor can snap to: a window, an Accessibility element or a Vision rectangle.
/// `parentID` links an element to the candidate that holds it, so the hierarchy survives merging.
public struct Candidate: Hashable, Sendable, Codable, Identifiable {
  public var id: Int
  public var frame: Rect
  public var source: CandidateSource
  public var name: String
  public var parentID: Int?

  public init(id: Int, frame: Rect, source: CandidateSource, name: String, parentID: Int? = nil) {
    self.id = id
    self.frame = frame
    self.source = source
    self.name = name
    self.parentID = parentID
  }
}
