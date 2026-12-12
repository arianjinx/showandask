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
///
/// Candidates belong to a window: a window to itself, an element or a Vision rectangle to the window
/// at the top of its breadcrumb. Window ids run front to back, so the lowest id under the cursor is
/// the window a person sees there, and only it and what belongs to it can be hovered. Vision
/// rectangles count only for a window whose Accessibility read came back empty. The hoverable
/// candidates are kept sorted smallest first, so a hit test is one ordered scan.
public struct CandidateIndex: Sendable {
  public static let minimumSide = 24.0

  public private(set) var candidates: [Candidate]
  /// The candidates a person can see, for drag snapping: none of a window hidden behind one in front. SEL-1.
  public private(set) var visible: [Candidate] = []
  private var hoverable: [Candidate] = []
  private var byID: [Int: Candidate] = [:]
  private var windows: [Candidate] = []
  /// The window each candidate belongs to. A candidate outside every window has no entry.
  private var owners: [Int: Int] = [:]
  /// The windows whose Accessibility read has finished, with nil for a read of the bare display.
  private var elementsRead: Set<Int?> = []
  /// The windows that have Accessibility elements, with nil for elements outside every window.
  private var windowsWithElements: Set<Int?> = []

  public init(_ candidates: [Candidate]) {
    self.candidates = []
    merge(candidates)
  }

  /// Adds candidates that arrived later, such as Vision results. Ids must be new.
  public mutating func merge(_ more: [Candidate]) {
    assert(Set(more.map(\.id)).count == more.count && more.allSatisfy { byID[$0.id] == nil }, "candidate ids must be new")
    candidates += more
    for candidate in more { byID[candidate.id] = candidate }
    reindex()
  }

  /// Adds the Accessibility elements read for `window`, or for the bare display when nil, even when
  /// the read found none. The top elements get `window` as their parent. CAP-3.
  public mutating func mergeElements(_ elements: [Candidate], of window: Int?) {
    elementsRead.insert(window)
    merge(elements.map { element in
      var element = element
      if element.parentID == nil { element.parentID = window }
      return element
    })
  }

  /// The frontmost window containing `point`.
  public func frontWindow(at point: Point) -> Candidate? {
    windows.first { $0.frame.contains(point) }
  }

  /// The frontmost window containing `point` and the candidates of that window that contain it, each
  /// with both sides at least `minimumSide`, smallest first. With `windowsOnly`, only the window. CAP-4, CAP-7.
  public func stack(at point: Point, windowsOnly: Bool) -> [Candidate] {
    let front = frontWindow(at: point)
    if windowsOnly { return [front].compactMap { $0 }.filter(Self.isHoverable) }
    return hoverable.filter { $0.frame.contains(point) && shows($0, in: front?.id) }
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
  /// candidates of the same window that neither hold it nor sit in it. Largest first, at most `limit`. CAP-4.
  public func neighbors(of candidate: Candidate, limit: Int = 40) -> [Rect] {
    let chain = breadcrumb(for: candidate)
    guard let root = chain.first else { return [] }
    let window = owners[candidate.id]
    let ancestors = chain.dropLast().map(\.frame)
    let siblings = hoverable.lazy
      .filter { $0.id != candidate.id && self.shows($0, in: window) && root.frame.contains($0.frame) }
      .filter { !$0.frame.contains(candidate.frame) && !candidate.frame.contains($0.frame) }
      .map(\.frame)
    var rects = ancestors
    for frame in siblings.reversed() where rects.count < limit && !rects.contains(frame) { rects.append(frame) }
    return Array(rects.prefix(limit))
  }

  /// The candidate that holds `candidate`: its `parentID` when that candidate is indexed, or else the
  /// smallest larger candidate of the same source whose frame contains it, or else the frontmost window
  /// that contains it. A window without an indexed parent is outermost.
  public func parent(of candidate: Candidate) -> Candidate? {
    if let parentID = candidate.parentID, let parent = byID[parentID] { return parent }
    guard candidate.source != .window else { return nil }
    let holder = candidates
      .filter {
        $0.source == candidate.source && $0.id != candidate.id && $0.frame.area > candidate.frame.area
          && $0.frame.contains(candidate.frame)
      }
      .min { $0.frame.area < $1.frame.area }
    return holder ?? windows.first { $0.frame.contains(candidate.frame) }
  }

  /// True when `candidate` belongs to `window`, or to no window when nil, and its source counts there.
  private func shows(_ candidate: Candidate, in window: Int?) -> Bool {
    guard owners[candidate.id] == window else { return false }
    return candidate.source != .vision || (elementsRead.contains(window) && !windowsWithElements.contains(window))
  }

  private mutating func reindex() {
    windows = candidates.filter { $0.source == .window }.sorted { $0.id < $1.id }
    owners = [:]
    for candidate in candidates { owners[candidate.id] = owner(of: candidate) }
    windowsWithElements = Set(candidates.filter { $0.source == .element }.map { owners[$0.id] })
    hoverable = candidates.filter(Self.isHoverable).sorted(by: Self.hoversFirst)
    let hidden = Set(windows.enumerated().filter { index, window in
      windows[..<index].contains { $0.frame.contains(window.frame) }
    }.map(\.element.id))
    visible = candidates.filter { candidate in
      let window = owners[candidate.id]
      return (window.map { !hidden.contains($0) } ?? true) && shows(candidate, in: window)
    }
  }

  /// The window at the top of `candidate`'s breadcrumb, reusing the owners already worked out.
  private func owner(of candidate: Candidate) -> Int? {
    var seen: Set<Int> = []
    var current: Candidate? = candidate
    while let step = current, seen.insert(step.id).inserted {
      if step.source == .window { return step.id }
      if let known = owners[step.id] { return known }
      current = parent(of: step)
    }
    return nil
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
