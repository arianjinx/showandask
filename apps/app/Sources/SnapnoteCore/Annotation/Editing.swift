import Foundation

/// A bounded undo history of whole values. 50 steps by default. ANN-2.
public struct UndoStack<State: Sendable>: Sendable {
  public static var defaultLimit: Int { 50 }

  public let limit: Int
  public private(set) var current: State
  private var past: [State] = []
  private var future: [State] = []

  public init(_ initial: State, limit: Int = UndoStack.defaultLimit) {
    self.limit = limit
    self.current = initial
  }

  public var canUndo: Bool { !past.isEmpty }
  public var canRedo: Bool { !future.isEmpty }

  /// Records `next` as the new state and clears the redo history.
  public mutating func push(_ next: State) {
    past.append(current)
    if past.count > limit { past.removeFirst(past.count - limit) }
    future.removeAll()
    current = next
  }

  public mutating func undo() {
    guard let previous = past.popLast() else { return }
    future.append(current)
    current = previous
  }

  public mutating func redo() {
    guard let next = future.popLast() else { return }
    past.append(current)
    current = next
  }
}

/// Edits on a shot, each returning a new shot. Annotations stay in display-local points, so
/// re-cropping the selection leaves them at their screen positions. ANN-3, ANN-6.
extension Shot {
  /// Adds a mark with the next annotation id.
  public func adding(_ shape: AnnotationShape, color: MarkColor) -> (shot: Shot, id: Int) {
    var shot = self
    let id = shot.nextAnnotationID
    shot.annotations.append(Annotation(id: id, shape: shape, color: color))
    shot.nextAnnotationID += 1
    return (shot, id)
  }

  public func moving(_ id: Int, dx: Double, dy: Double) -> Shot {
    updating(id) { $0.shape = $0.shape.moved(dx: dx, dy: dy) }
  }

  public func resizing(_ id: Int, to rect: Rect) -> Shot {
    updating(id) { $0.shape = $0.shape.resized(to: rect) }
  }

  public func recoloring(_ id: Int, to color: MarkColor) -> Shot {
    updating(id) { $0.color = color }
  }

  /// Removes a mark. Removing a marker renumbers the later markers and their prompt lines. ANN-5.
  public func removing(_ id: Int) -> Shot {
    MarkerNumbering.remove(id, from: self)
  }

  /// Sets a new selection. Annotations keep their display-local positions. ANN-6.
  public func recropped(to selection: Rect) -> Shot {
    var shot = self
    shot.selection = selection
    return shot
  }

  /// The topmost annotation under `point`, if any.
  public func annotation(at point: Point, tolerance: Double) -> Annotation? {
    annotations.last { $0.contains(point, tolerance: tolerance) }
  }

  private func updating(_ id: Int, _ change: (inout Annotation) -> Void) -> Shot {
    var shot = self
    guard let index = shot.annotations.firstIndex(where: { $0.id == id }) else { return self }
    change(&shot.annotations[index])
    return shot
  }
}

/// Marker placement and deletion, which keep marker numbers and prompt lines in step. ANN-5.
public enum MarkerNumbering {
  /// Places the next marker at `center`, appends its prompt line, and returns the cursor offset
  /// (a UTF-16 offset into the new prompt) where typing continues.
  public static func addMarker(to shot: Shot, at center: Point, color: MarkColor) -> (shot: Shot, cursor: Int) {
    let number = shot.markerNumbers.count + 1
    var (next, _) = shot.adding(.marker(center: center, number: number), color: color)
    let needsBreak = !next.prompt.isEmpty && !next.prompt.hasSuffix("\n")
    next.prompt += (needsBreak ? "\n" : "") + PromptComposer.prefix(for: number)
    return (next, next.prompt.utf16.count)
  }

  /// Removes an annotation. Deleting a marker renumbers later markers and their prompt lines.
  public static func remove(_ id: Int, from shot: Shot) -> Shot {
    var next = shot
    guard let index = next.annotations.firstIndex(where: { $0.id == id }) else { return shot }
    let removed = next.annotations.remove(at: index)
    guard let deleted = removed.markerNumber else { return next }

    next.annotations = next.annotations.map { annotation in
      guard case .marker(let center, let number) = annotation.shape, number > deleted else { return annotation }
      var renumbered = annotation
      renumbered.shape = .marker(center: center, number: number - 1)
      return renumbered
    }
    next.prompt = renumberedPrompt(shot.prompt, deleting: deleted, markers: Set(shot.markerNumbers))
    return next
  }

  private static func renumberedPrompt(_ prompt: String, deleting deleted: Int, markers: Set<Int>) -> String {
    var droppedLine = false
    let rawLines = prompt.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    let lines = rawLines.compactMap { raw -> String? in
      let line = PromptComposer.line(parsing: raw)
      guard let marker = line.marker, markers.contains(marker), marker >= deleted else { return raw }
      if marker == deleted {
        if droppedLine { return raw }
        droppedLine = true
        return nil
      }
      return PromptComposer.prefix(for: marker - 1) + line.text
    }
    return lines.joined(separator: "\n")
  }
}
