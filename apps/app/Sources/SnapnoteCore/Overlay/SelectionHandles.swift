import Foundation

/// A corner of a selection, where a handle sits. SEL-4.
public enum Corner: CaseIterable, Hashable, Sendable {
  case topLeft, topRight, bottomLeft, bottomRight

  /// The corner that `moving` makes with `anchor`: the one a drag from `anchor` to `moving` pulls.
  public init(of moving: Point, from anchor: Point) {
    switch (moving.x < anchor.x, moving.y < anchor.y) {
    case (true, true): self = .topLeft
    case (false, true): self = .topRight
    case (true, false): self = .bottomLeft
    case (false, false): self = .bottomRight
    }
  }

  /// The left or right edge this corner sits on: ← and → move it.
  public var xEdge: Edge { self == .topLeft || self == .bottomLeft ? .left : .right }
  /// The top or bottom edge this corner sits on: ↑ and ↓ move it.
  public var yEdge: Edge { self == .topLeft || self == .topRight ? .top : .bottom }

  public var opposite: Corner {
    switch self {
    case .topLeft: .bottomRight
    case .topRight: .bottomLeft
    case .bottomLeft: .topRight
    case .bottomRight: .topLeft
    }
  }

  public func point(in rect: Rect) -> Point {
    Point(x: rect.value(of: xEdge), y: rect.value(of: yEdge))
  }
}

/// The four corner handles of a selection. SEL-4.
public enum SelectionHandles {
  /// How far from a corner, in points, a press still grabs its handle.
  public static let reach = 8.0

  /// The corner whose handle is under `point`, if any.
  public static func corner(at point: Point, of selection: Rect) -> Corner? {
    Corner.allCases.first {
      let corner = $0.point(in: selection)
      return abs(corner.x - point.x) <= reach && abs(corner.y - point.y) <= reach
    }
  }
}
