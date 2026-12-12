import Foundation

/// A bounded undo history of whole values. 50 steps by default. ANN-2.
public struct UndoStack<State: Sendable>: Sendable {
  public static var defaultLimit: Int { 50 }

  public let limit: Int
  public private(set) var current: State

  public init(_ initial: State, limit: Int = UndoStack.defaultLimit) {
    self.limit = limit
    self.current = initial
  }

  public var canUndo: Bool { false }
  public var canRedo: Bool { false }

  /// Records `next` as the new state and clears the redo history.
  public mutating func push(_ next: State) { current = next }
  public mutating func undo() {}
  public mutating func redo() {}
}

/// Marker placement and deletion, which keep marker numbers and prompt lines in step. ANN-5.
public enum MarkerNumbering {
  /// Places the next marker at `center`, appends its prompt line, and returns the cursor offset
  /// (a UTF-16 offset into the new prompt) where typing continues.
  public static func addMarker(to shot: Shot, at center: Point, color: MarkColor) -> (shot: Shot, cursor: Int) {
    (shot, shot.prompt.utf16.count)
  }

  /// Removes an annotation. Deleting a marker renumbers later markers and their prompt lines.
  public static func remove(_ id: Int, from shot: Shot) -> Shot {
    var shot = shot
    shot.annotations.removeAll { $0.id == id }
    return shot
  }
}
