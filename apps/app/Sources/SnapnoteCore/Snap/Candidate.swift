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

extension CandidateSource {
  /// Which of two same-sized candidates hovers first: an element has a name, a window is the fallback.
  var hoverRank: Int {
    switch self {
    case .element: 0
    case .vision: 1
    case .window: 2
    }
  }
}

/// Every candidate on one display, indexed for hover hit-testing under 1 ms. CAP-3, CAP-4.
/// The hoverable candidates are kept sorted smallest first, so a hit test is one ordered scan.
public struct CandidateIndex: Sendable {
  public static let minimumSide = 24.0

  public private(set) var candidates: [Candidate]
  private var hoverable: [Candidate] = []
  private var byID: [Int: Candidate] = [:]

  public init(_ candidates: [Candidate]) {
    self.candidates = []
    merge(candidates)
  }

  /// Adds candidates that arrived later, such as Accessibility or Vision results. Ids must be new.
  public mutating func merge(_ more: [Candidate]) {
    assert(Set(more.map(\.id)).count == more.count && more.allSatisfy { byID[$0.id] == nil }, "candidate ids must be new")
    candidates += more
    for candidate in more { byID[candidate.id] = candidate }
    hoverable = candidates.filter(Self.isHoverable).sorted(by: Self.hoversFirst)
  }

  /// Candidates containing `point` with both sides at least `minimumSide`, smallest first.
  /// With `windowsOnly`, only windows count. CAP-4, CAP-7.
  public func stack(at point: Point, windowsOnly: Bool) -> [Candidate] {
    hoverable.filter { (!windowsOnly || $0.source == .window) && $0.frame.contains(point) }
  }

  /// The chain from the outermost candidate down to `candidate`, for the breadcrumb. CAP-4.
  public func breadcrumb(for candidate: Candidate) -> [Candidate] {
    var chain = [candidate]
    var seen: Set<Int> = [candidate.id]
    var current = candidate
    while let parent = parent(of: current), seen.insert(parent.id).inserted {
      chain.append(parent)
      current = parent
    }
    return chain.reversed()
  }

  /// The other candidates worth a faint outline while `candidate` is hovered: its ancestors, and the
  /// candidates inside the same outermost window that neither hold it nor sit in it. Largest first,
  /// at most `limit`. CAP-4.
  public func neighbors(of candidate: Candidate, limit: Int = 40) -> [Rect] {
    let chain = breadcrumb(for: candidate)
    guard let root = chain.first else { return [] }
    let ancestors = chain.dropLast().map(\.frame)
    let siblings = hoverable.lazy
      .filter { $0.id != candidate.id && root.frame.contains($0.frame) && !$0.frame.contains(candidate.frame) && !candidate.frame.contains($0.frame) }
      .map(\.frame)
    var rects = ancestors
    for frame in siblings.reversed() where rects.count < limit && !rects.contains(frame) { rects.append(frame) }
    return Array(rects.prefix(limit))
  }

  /// The candidate that holds `candidate`: its `parentID` when that candidate is indexed, or else the
  /// smallest larger candidate whose frame contains it. A window without an indexed parent is outermost.
  public func parent(of candidate: Candidate) -> Candidate? {
    if let parentID = candidate.parentID, let parent = byID[parentID] { return parent }
    guard candidate.source != .window else { return nil }
    return candidates
      .filter { $0.id != candidate.id && $0.frame.area > candidate.frame.area && $0.frame.contains(candidate.frame) }
      .min { $0.frame.area < $1.frame.area }
  }

  private static func isHoverable(_ candidate: Candidate) -> Bool {
    candidate.frame.width >= minimumSide && candidate.frame.height >= minimumSide
  }

  private static func hoversFirst(_ a: Candidate, _ b: Candidate) -> Bool {
    if a.frame.area != b.frame.area { return a.frame.area < b.frame.area }
    if a.source.hoverRank != b.source.hoverRank { return a.source.hoverRank < b.source.hoverRank }
    return a.id < b.id
  }
}

/// The hover pick: which candidate in the stack under the cursor is outlined.
/// The stack is smallest first, and `level` indexes it. CAP-5.
public struct HoverPick: Hashable, Sendable {
  public private(set) var stack: [Candidate]
  public private(set) var level: Int

  public init(stack: [Candidate]) {
    self.stack = stack
    self.level = 0
  }

  public var current: Candidate? { stack.indices.contains(level) ? stack[level] : nil }

  /// Outlines `candidate` again when the stack still holds it, so candidates that arrive late
  /// keep the level the person chose. Otherwise the level stays where it is.
  public mutating func select(_ candidate: Candidate?) {
    guard let candidate, let found = stack.firstIndex(where: { $0.id == candidate.id }) else { return }
    level = found
  }

  /// ↑: the next larger candidate in the stack. Stays on the outermost.
  public mutating func parent() {
    level = min(level + 1, max(stack.count - 1, 0))
  }

  /// ↓: back to the next smaller candidate in the stack. Stays on the smallest.
  public mutating func child() {
    level = max(level - 1, 0)
  }

  /// Tab: moves to the next candidate after the current one, in stack order and wrapping around,
  /// that neither contains the current frame nor sits inside it. Those are the candidates that
  /// overlap the current one at the cursor without being its parent or child, such as a Vision
  /// rectangle that crosses an element. When every candidate is nested, Tab moves to the next
  /// candidate in the stack and wraps from the largest back to the smallest.
  public mutating func cycle() {
    guard let current, stack.count > 1 else { return }
    let order = (1..<stack.count).map { (level + $0) % stack.count }
    let overlapping = order.first { !Self.nested(stack[$0].frame, current.frame) }
    level = overlapping ?? order[0]
  }

  private static func nested(_ a: Rect, _ b: Rect) -> Bool {
    a.contains(b) || b.contains(a)
  }
}
