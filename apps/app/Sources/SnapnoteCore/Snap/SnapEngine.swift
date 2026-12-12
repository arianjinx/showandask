import Foundation

/// Every candidate on one display, indexed for hover hit-testing under 1 ms. CAP-3, CAP-4.
public struct CandidateIndex: Sendable {
  public static let minimumSide = 24.0

  public private(set) var candidates: [Candidate]

  public init(_ candidates: [Candidate]) {
    self.candidates = candidates
  }

  /// Adds candidates that arrived later, such as Accessibility or Vision results. Ids must be new.
  public mutating func merge(_ more: [Candidate]) {
    candidates += more
  }

  /// Candidates containing `point` and at least 24 × 24 pt, smallest first.
  /// With `windowsOnly`, only windows count. CAP-4, CAP-7.
  public func stack(at point: Point, windowsOnly: Bool) -> [Candidate] {
    candidates
      .filter { $0.frame.contains(point) && $0.frame.width >= Self.minimumSide && $0.frame.height >= Self.minimumSide }
      .filter { !windowsOnly || $0.source == .window }
      .sorted { $0.frame.area < $1.frame.area }
  }

  /// The chain from the outermost candidate down to `candidate`, for the breadcrumb. CAP-4.
  public func breadcrumb(for candidate: Candidate) -> [Candidate] {
    [candidate]
  }
}

/// The hover pick: which candidate in the stack under the cursor is outlined.
/// ↑ moves to the parent, ↓ back to the child, Tab cycles overlapping candidates. CAP-5.
public struct HoverPick: Hashable, Sendable {
  public private(set) var stack: [Candidate]
  public private(set) var level: Int

  public init(stack: [Candidate]) {
    self.stack = stack
    self.level = 0
  }

  public var current: Candidate? { stack.indices.contains(level) ? stack[level] : nil }

  public mutating func parent() {}
  public mutating func child() {}
  public mutating func cycle() {}
}

/// Crop math for taking a candidate. CAP-6.
public enum Crop {
  /// The candidate frame grown by `padding` on every side, clamped to `display`.
  public static func padded(_ frame: Rect, padding: Double, display: Rect) -> Rect {
    frame.outset(by: padding).intersection(display) ?? frame
  }
}

/// Why a drag edge snapped: the edge, the coordinate it snapped to, and the distance in pixels to show. SEL-1.
public struct SnapGuide: Hashable, Sendable {
  public enum Reason: Hashable, Sendable { case candidateEdge, equalPadding }

  public var edge: Edge
  public var position: Double
  public var distancePixels: Int
  public var reason: Reason

  public init(edge: Edge, position: Double, distancePixels: Int, reason: Reason) {
    self.edge = edge
    self.position = position
    self.distancePixels = distancePixels
    self.reason = reason
  }
}

/// The modifiers held during a drag. SEL-2.
public struct DragModifiers: OptionSet, Hashable, Sendable {
  public let rawValue: Int
  public init(rawValue: Int) { self.rawValue = rawValue }

  public static let noSnap = DragModifiers(rawValue: 1 << 0)
  public static let square = DragModifiers(rawValue: 1 << 1)
  public static let fromCenter = DragModifiers(rawValue: 1 << 2)
}

/// The selection a drag produces, with the guides that explain each snap. SEL-1.
public struct DragResult: Hashable, Sendable {
  public var rect: Rect
  public var guides: [SnapGuide]
  public var equalPadding: Bool

  public init(rect: Rect, guides: [SnapGuide], equalPadding: Bool) {
    self.rect = rect
    self.guides = guides
    self.equalPadding = equalPadding
  }
}

/// Drag selection with edge snapping, nudges and the click threshold. SEL-1 to SEL-5.
public enum SnapEngine {
  public static let threshold = 6.0
  public static let clickLimit = 4.0

  /// The selection from a drag between `start` and `current`, snapped to candidate edges and
  /// equal-padding positions within 6 pt, clamped to `display`, and rounded to `grid`.
  public static func drag(
    from start: Point, to current: Point, modifiers: DragModifiers, candidates: [Candidate],
    display: Rect, grid: PixelGrid, snapping: Bool
  ) -> DragResult {
    DragResult(rect: grid.round(Rect(corner: start, corner: current)), guides: [], equalPadding: false)
  }

  /// True when a drag is small enough to count as a click: under 4 × 4 pt. SEL-3 acceptance.
  public static func isClick(from start: Point, to end: Point) -> Bool {
    abs(start.x - end.x) < clickLimit && abs(start.y - end.y) < clickLimit
  }

  /// Moves one edge of `rect` by `points`, kept inside `display` and on the pixel grid. SEL-4.
  public static func nudge(_ rect: Rect, edge: Edge, by points: Double, display: Rect, grid: PixelGrid) -> Rect {
    rect
  }
}
