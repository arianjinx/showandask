import Foundation

/// The windows whose Accessibility elements one capture has read, so each is read once. CAP-3.
/// Window candidate ids restart on every display, so a window is known by its display and its id.
public struct ElementLookups: Sendable {
  /// The most lookups one capture makes.
  public static let limit = 32

  private struct Key: Hashable {
    var display: UInt32
    var window: Int?
  }

  private var done: Set<Key> = []

  public init() {}

  /// Claims a lookup for the frontmost window under `cursor`, or for the bare display when no window
  /// is there. Window ids run front to back, so the lowest id under the cursor is the frontmost.
  /// Returns the lookup's number, from 1, or nil when that window was read already or `limit` is reached.
  public mutating func claim(under cursor: DisplayPoint, in index: CandidateIndex?) -> Int? {
    guard done.count < Self.limit else { return nil }
    let front = index?.candidates
      .filter { $0.source == .window && $0.frame.contains(cursor.point) }
      .min { $0.id < $1.id }
    guard done.insert(Key(display: cursor.display, window: front?.id)).inserted else { return nil }
    return done.count
  }
}
