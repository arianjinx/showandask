import Foundation

/// A point in display-local points. The origin is the display's top-left corner and y grows downward.
public struct Point: Hashable, Sendable, Codable {
  public var x: Double
  public var y: Double

  public init(x: Double, y: Double) {
    self.x = x
    self.y = y
  }

  public static let zero = Point(x: 0, y: 0)
}

/// A width and height in points.
public struct Size: Hashable, Sendable, Codable {
  public var width: Double
  public var height: Double

  public init(width: Double, height: Double) {
    self.width = width
    self.height = height
  }
}

/// An axis-aligned rectangle in display-local points, top-left origin, y down.
public struct Rect: Hashable, Sendable, Codable {
  public var origin: Point
  public var size: Size

  public init(origin: Point, size: Size) {
    self.origin = origin
    self.size = size
  }

  public init(x: Double, y: Double, width: Double, height: Double) {
    self.init(origin: Point(x: x, y: y), size: Size(width: width, height: height))
  }

  /// The rectangle spanned by two corners, in any order.
  public init(corner a: Point, corner b: Point) {
    self.init(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
  }

  public var width: Double { size.width }
  public var height: Double { size.height }
  public var minX: Double { origin.x }
  public var minY: Double { origin.y }
  public var maxX: Double { origin.x + size.width }
  public var maxY: Double { origin.y + size.height }
  public var center: Point { Point(x: origin.x + size.width / 2, y: origin.y + size.height / 2) }
  public var area: Double { size.width * size.height }
  public var isEmpty: Bool { size.width <= 0 || size.height <= 0 }

  public func contains(_ point: Point) -> Bool {
    point.x >= minX && point.x < maxX && point.y >= minY && point.y < maxY
  }

  public func contains(_ other: Rect) -> Bool {
    other.minX >= minX && other.maxX <= maxX && other.minY >= minY && other.maxY <= maxY
  }

  /// Grows the rectangle by `amount` on every side. A negative amount shrinks it.
  public func outset(by amount: Double) -> Rect {
    Rect(x: minX - amount, y: minY - amount, width: width + 2 * amount, height: height + 2 * amount)
  }

  /// The overlap of two rectangles, or nil when they do not overlap.
  public func intersection(_ other: Rect) -> Rect? {
    let x0 = max(minX, other.minX), y0 = max(minY, other.minY)
    let x1 = min(maxX, other.maxX), y1 = min(maxY, other.maxY)
    guard x1 > x0, y1 > y0 else { return nil }
    return Rect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
  }

  /// The part of the rectangle inside `bounds`. A rectangle wholly outside collapses to an empty
  /// rectangle on the nearest edge of `bounds`.
  public func clamped(to bounds: Rect) -> Rect {
    let x0 = minX.clamped(bounds.minX, bounds.maxX), x1 = maxX.clamped(bounds.minX, bounds.maxX)
    let y0 = minY.clamped(bounds.minY, bounds.maxY), y1 = maxY.clamped(bounds.minY, bounds.maxY)
    return Rect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
  }

  public func offset(dx: Double, dy: Double) -> Rect {
    Rect(x: minX + dx, y: minY + dy, width: width, height: height)
  }

  /// The coordinate of one edge: x for left and right, y for top and bottom.
  public func value(of edge: Edge) -> Double {
    switch edge {
    case .left: minX
    case .right: maxX
    case .top: minY
    case .bottom: maxY
    }
  }

  /// A copy with one edge moved to `value`, keeping the opposite edge in place.
  public func moving(_ edge: Edge, to value: Double) -> Rect {
    switch edge {
    case .left: Rect(x: value, y: minY, width: maxX - value, height: height)
    case .right: Rect(x: minX, y: minY, width: value - minX, height: height)
    case .top: Rect(x: minX, y: value, width: width, height: maxY - value)
    case .bottom: Rect(x: minX, y: minY, width: width, height: value - minY)
    }
  }
}

/// One side of a rectangle.
public enum Edge: CaseIterable, Hashable, Sendable, Codable {
  case left, right, top, bottom

  public var isVertical: Bool { self == .left || self == .right }
}

/// The device pixel grid of one display. `scale` is device pixels per point: 1 or 2, sometimes 3.
public struct PixelGrid: Hashable, Sendable {
  public let scale: Double

  public init(scale: Double) {
    precondition(scale > 0, "a pixel grid needs a positive scale")
    self.scale = scale
  }

  public func round(_ value: Double) -> Double { (value * scale).rounded() / scale }

  /// Rounds every edge to the nearest device pixel, so an export at `scale` has whole-pixel size.
  public func round(_ rect: Rect) -> Rect {
    let x0 = round(rect.minX), y0 = round(rect.minY)
    return Rect(x: x0, y: y0, width: round(rect.maxX) - x0, height: round(rect.maxY) - y0)
  }

  /// The size in device pixels of a rectangle already on the grid.
  public func pixelSize(of rect: Rect) -> (width: Int, height: Int) {
    (Int((rect.width * scale).rounded()), Int((rect.height * scale).rounded()))
  }
}

extension Double {
  /// The value limited to `low...high`. When `low` exceeds `high`, `low` wins.
  func clamped(_ low: Double, _ high: Double) -> Double { Swift.max(low, Swift.min(self, high)) }
}
