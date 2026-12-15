import Foundation

/// Crop math for taking a candidate. CAP-6.
public enum Crop {
  /// The candidate frame grown by `padding` on every side, clamped to `display`.
  public static func padded(_ frame: Rect, padding: Double, display: Rect) -> Rect {
    frame.outset(by: padding).clamped(to: display)
  }

  /// The candidate frame with no padding, clamped to `display`. ⌥-click.
  public static func tight(_ frame: Rect, display: Rect) -> Rect {
    frame.clamped(to: display)
  }
}

/// Why a drag edge snapped: the edge, the coordinate it snapped to, and the distance in pixels to show.
/// For `candidateEdge` the distance is how far the edge jumped to reach the candidate edge.
/// For `equalPadding` it is the padding between the selection and the candidate inside it. SEL-1.
public struct SnapGuide: Hashable, Sendable {
  public enum Reason: Hashable, Sendable { case candidateEdge, equalPadding }

  public let edge: Edge
  public let position: Double
  public let distancePixels: Int
  public let reason: Reason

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
  public let rect: Rect
  public let guides: [SnapGuide]
  public let equalPadding: Bool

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
  public static let nudgeStep = 1.0
  public static let largeNudgeStep = 10.0

  /// The selection from a drag between `start` and `current`, clamped to `display` and rounded to `grid`.
  ///
  /// `.square` locks a square and `.fromCenter` grows the selection around `start`. Unless `snapping`
  /// is off or `.noSnap` or `.square` is held, each edge moves to the nearest candidate edge or
  /// equal-padding position within `threshold`. With `.fromCenter` the opposite edge mirrors the snap.
  public static func drag(
    from start: Point, to current: Point, modifiers: DragModifiers, candidates: [Candidate],
    display: Rect, grid: PixelGrid, snapping: Bool
  ) -> DragResult {
    let drawn = shape(from: start, to: current, modifiers: modifiers, display: display)
    let snaps = snapping && modifiers.isDisjoint(with: [.noSnap, .square])
    guard snaps else { return DragResult(rect: grid.round(drawn), guides: [], equalPadding: false) }

    let snapper = EdgeSnapper(rect: drawn, candidates: candidates, display: display)
    let chosen = snapper.choose(mirrored: modifiers.contains(.fromCenter))
    let rect = grid.round(chosen.apply(to: drawn).clamped(to: display))
    let guides = chosen.guides(scale: grid.scale)
    return DragResult(rect: rect, guides: guides, equalPadding: snapper.hasEqualPadding(rect, grid: grid))
  }

  /// True when a drag is small enough to count as a click: under 4 × 4 pt. SEL-3 acceptance.
  public static func isClick(from start: Point, to end: Point) -> Bool {
    abs(start.x - end.x) < clickLimit && abs(start.y - end.y) < clickLimit
  }

  /// True when a selection has a side under `clickLimit`, such as a straight 60 × 0 pt drag.
  /// It has no area to annotate, so the overlay treats its release as a click. SEL-3.
  public static func isTooThin(_ rect: Rect) -> Bool {
    rect.width < clickLimit || rect.height < clickLimit
  }

  /// Moves one edge of `rect` by `points`, kept inside `display` and on the pixel grid.
  /// The edge stops one device pixel short of the opposite edge, so the rect never inverts. SEL-4.
  public static func nudge(_ rect: Rect, edge: Edge, by points: Double, display: Rect, grid: PixelGrid) -> Rect {
    let rect = grid.round(rect)
    let pixel = 1 / grid.scale
    let (low, high): (Double, Double) =
      switch edge {
      case .left: (display.minX, rect.maxX - pixel)
      case .right: (rect.minX + pixel, display.maxX)
      case .top: (display.minY, rect.maxY - pixel)
      case .bottom: (rect.minY + pixel, display.maxY)
      }
    let moved = grid.round(rect.value(of: edge) + points).clamped(grid.round(low), grid.round(high))
    return rect.moving(edge, to: moved)
  }

  private static func shape(from start: Point, to current: Point, modifiers: DragModifiers, display: Rect) -> Rect {
    var dx = current.x - start.x
    var dy = current.y - start.y
    if modifiers.contains(.square) {
      let side = max(abs(dx), abs(dy))
      dx = dx < 0 ? -side : side
      dy = dy < 0 ? -side : side
    }
    let drawn =
      modifiers.contains(.fromCenter)
      ? Rect(x: start.x - abs(dx), y: start.y - abs(dy), width: 2 * abs(dx), height: 2 * abs(dy))
      : Rect(corner: start, corner: Point(x: start.x + dx, y: start.y + dy))
    let clamped = drawn.clamped(to: display)
    guard modifiers.contains(.square), clamped.width != clamped.height else { return clamped }
    let side = min(clamped.width, clamped.height)
    if modifiers.contains(.fromCenter) {
      let center = clamped.center
      return Rect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
    }
    let x = dx < 0 ? start.x - side : start.x
    let y = dy < 0 ? start.y - side : start.y
    return Rect(x: x, y: y, width: side, height: side)
  }
}

/// One edge's move to a snap target.
struct EdgeSnap: Hashable {
  let edge: Edge
  let position: Double
  let jump: Double
  let reason: SnapGuide.Reason
  let padding: Double
}

/// The snaps a drag chose, at most one per edge, with the moves they imply.
struct ChosenSnaps {
  let snaps: [EdgeSnap]
  let mirrors: [Edge: Double]

  func apply(to rect: Rect) -> Rect {
    func value(_ edge: Edge) -> Double {
      mirrors[edge] ?? snaps.last(where: { $0.edge == edge })?.position ?? rect.value(of: edge)
    }
    let left = value(.left), right = value(.right), top = value(.top), bottom = value(.bottom)
    let (x0, x1) = left < right ? (left, right) : (rect.minX, rect.maxX)
    let (y0, y1) = top < bottom ? (top, bottom) : (rect.minY, rect.maxY)
    return Rect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
  }

  func guides(scale: Double) -> [SnapGuide] {
    snaps.map { snap in
      let distance = snap.reason == .equalPadding ? snap.padding : snap.jump
      return SnapGuide(
        edge: snap.edge, position: snap.position, distancePixels: Int((distance * scale).rounded()), reason: snap.reason)
    }
  }
}

/// Finds the snap targets for each edge of a drawn selection. SEL-1.
struct EdgeSnapper {
  /// Room for floating-point error when comparing paddings that sit on the pixel grid.
  static let roundingSlack = 1e-9

  let rect: Rect
  let candidates: [Candidate]
  let display: Rect
  let inner: Candidate?

  init(rect: Rect, candidates: [Candidate], display: Rect) {
    self.rect = rect
    self.candidates = candidates
    self.display = display
    self.inner = candidates
      .filter { $0.frame != rect && !$0.frame.isEmpty && rect.contains($0.frame) }
      .max { $0.frame.area < $1.frame.area }
  }

  /// The best snap for every edge that has one. When `mirrored`, each axis keeps only its closer
  /// snap and moves the opposite edge by the same amount the other way.
  func choose(mirrored: Bool) -> ChosenSnaps {
    let padding = equalPaddingSnaps()
    let best = Edge.allCases.compactMap { edge in
      [candidateEdgeSnap(edge), padding[edge]].compactMap { $0 }.min(by: Self.closer)
    }
    guard mirrored else { return ChosenSnaps(snaps: best, mirrors: [:]) }
    let axes: [(Edge, Edge)] = [(.left, .right), (.top, .bottom)]
    var snaps: [EdgeSnap] = []
    var mirrors: [Edge: Double] = [:]
    for (low, high) in axes {
      guard let snap = best.filter({ $0.edge == low || $0.edge == high }).min(by: Self.closer) else { continue }
      let opposite = snap.edge == low ? high : low
      let shift = snap.position - rect.value(of: snap.edge)
      snaps.append(snap)
      mirrors[opposite] = rect.value(of: opposite) - shift
    }
    return ChosenSnaps(snaps: snaps, mirrors: mirrors)
  }

  /// True when the candidate inside the selection has the same padding on all four sides,
  /// to within one device pixel.
  func hasEqualPadding(_ selection: Rect, grid: PixelGrid) -> Bool {
    guard let inner, selection.contains(inner.frame) else { return false }
    let gaps = Edge.allCases.map { Self.gap($0, outer: selection, inner: inner.frame) }
    return gaps.max()! - gaps.min()! <= 1 / grid.scale + Self.roundingSlack
  }

  private func candidateEdgeSnap(_ edge: Edge) -> EdgeSnap? {
    let value = rect.value(of: edge)
    let range = edge.isVertical ? display.minX...display.maxX : display.minY...display.maxY
    var best: EdgeSnap?
    for candidate in candidates {
      let frame = candidate.frame
      let targets = edge.isVertical ? (frame.minX, frame.maxX) : (frame.minY, frame.maxY)
      for target in [targets.0, targets.1] where range.contains(target) {
        let jump = abs(target - value)
        guard jump <= SnapEngine.threshold, jump < best?.jump ?? .infinity else { continue }
        best = EdgeSnap(edge: edge, position: target, jump: jump, reason: .candidateEdge, padding: 0)
      }
    }
    return best
  }

  /// Picks the one padding that the most edges are within `SnapEngine.threshold` of, and snaps those edges to it.
  /// Needs at least two edges to agree.
  private func equalPaddingSnaps() -> [Edge: EdgeSnap] {
    guard let inner else { return [:] }
    let gaps = Edge.allCases.map { ($0, Self.gap($0, outer: rect, inner: inner.frame)) }
    let options = gaps.map { _, padding in
      (padding, gaps.filter { abs($0.1 - padding) <= SnapEngine.threshold })
    }
    guard
      let (padding, agreeing) = options.max(by: { a, b in
        a.1.count != b.1.count ? a.1.count < b.1.count : Self.spread(a) > Self.spread(b)
      }),
      agreeing.count >= 2
    else { return [:] }
    let target = inner.frame.outset(by: padding)
    return Dictionary(
      uniqueKeysWithValues: agreeing.map { edge, gap in
        (
          edge,
          EdgeSnap(
            edge: edge, position: target.value(of: edge), jump: abs(gap - padding), reason: .equalPadding,
            padding: padding)
        )
      })
  }

  private static func spread(_ option: (Double, [(Edge, Double)])) -> Double {
    option.1.reduce(0) { $0 + abs($1.1 - option.0) }
  }

  private static func gap(_ edge: Edge, outer: Rect, inner: Rect) -> Double {
    switch edge {
    case .left: inner.minX - outer.minX
    case .right: outer.maxX - inner.maxX
    case .top: inner.minY - outer.minY
    case .bottom: outer.maxY - inner.maxY
    }
  }

  private static func closer(_ a: EdgeSnap, _ b: EdgeSnap) -> Bool {
    a.jump != b.jump ? a.jump < b.jump : a.reason == .equalPadding && b.reason != .equalPadding
  }
}
