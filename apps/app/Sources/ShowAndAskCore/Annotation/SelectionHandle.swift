import Foundation

/// One of the eight grab points on the selection's edge: a corner, or the middle of a side. ANN-6, SEL-4.
public struct SelectionHandle: Hashable, Sendable {
  public let edges: Set<Edge>

  public init(edges: Set<Edge>) {
    self.edges = edges
  }

  public static let all: [SelectionHandle] = [
    [.left, .top], [.top], [.right, .top], [.right], [.right, .bottom], [.bottom], [.left, .bottom], [.left],
  ].map { SelectionHandle(edges: Set($0)) }

  /// What a press at `point` grabs: a corner when it is within `reach` of both its sides, or else the
  /// side it is within `reach` of, anywhere along it. Nil when it is farther than `reach` from every side.
  /// On a selection under twice `reach` across, the nearer side wins.
  public static func at(_ point: Point, on rect: Rect, reach: Double) -> SelectionHandle? {
    guard rect.outset(by: reach).contains(point) else { return nil }
    let edges = [
      nearer(point.x, low: rect.minX, high: rect.maxX, reach: reach, sides: (.left, .right)),
      nearer(point.y, low: rect.minY, high: rect.maxY, reach: reach, sides: (.top, .bottom)),
    ].compactMap { $0 }
    return edges.isEmpty ? nil : SelectionHandle(edges: Set(edges))
  }

  public func position(on rect: Rect) -> Point {
    let x = if edges.contains(.left) { rect.minX } else if edges.contains(.right) { rect.maxX } else { rect.center.x }
    let y = if edges.contains(.top) { rect.minY } else if edges.contains(.bottom) { rect.maxY } else { rect.center.y }
    return Point(x: x, y: y)
  }

  /// The selection with this handle dragged to `point`, kept inside `display` and at least `minimum` wide and tall.
  public func resize(_ rect: Rect, to point: Point, in display: Rect, minimum: Double) -> Rect {
    var minX = rect.minX, maxX = rect.maxX, minY = rect.minY, maxY = rect.maxY
    if edges.contains(.left) { minX = min(max(point.x, display.minX), maxX - minimum) }
    if edges.contains(.right) { maxX = max(min(point.x, display.maxX), minX + minimum) }
    if edges.contains(.top) { minY = min(max(point.y, display.minY), maxY - minimum) }
    if edges.contains(.bottom) { maxY = max(min(point.y, display.maxY), minY + minimum) }
    return Rect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
  }

  private static func nearer(_ value: Double, low: Double, high: Double, reach: Double, sides: (Edge, Edge)) -> Edge? {
    let toLow = abs(value - low), toHigh = abs(value - high)
    guard min(toLow, toHigh) <= reach else { return nil }
    return toLow <= toHigh ? sides.0 : sides.1
  }
}
