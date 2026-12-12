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
  /// is there. Returns nil when that window was read already or `limit` is reached.
  public mutating func claim(under cursor: DisplayPoint, in index: CandidateIndex?) -> ElementLookup? {
    guard done.count < Self.limit else { return nil }
    let window = index?.frontWindow(at: cursor.point)?.id
    guard done.insert(Key(display: cursor.display, window: window)).inserted else { return nil }
    return ElementLookup(number: done.count, window: window)
  }
}

/// One claimed Accessibility read: its number, from 1, and the window candidate it reads, nil for the bare display.
public struct ElementLookup: Hashable, Sendable {
  public var number: Int
  public var window: Int?

  public init(number: Int, window: Int?) {
    self.number = number
    self.window = window
  }
}
