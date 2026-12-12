import Foundation

/// The annotation tools, each with its key. ANN-2.
public enum Tool: String, CaseIterable, Hashable, Sendable, Codable {
  case arrow = "a", box = "r", highlight = "h", marker = "n", text = "t", redact = "b"

  /// The tool a fresh capture starts with.
  public static let initial = Tool.arrow

  public init?(key: Character) {
    self.init(rawValue: String(key).lowercased())
  }

  /// The key that picks this tool, as the toolbar shows it.
  public var key: Character { Character(rawValue.uppercased()) }
}

/// The four annotation colors in the order C cycles them. ANN-2.
public enum MarkColor: String, CaseIterable, Hashable, Sendable, Codable {
  case red, yellow, blue, green

  /// The color a fresh capture starts with.
  public static let initial = MarkColor.red

  public var next: MarkColor {
    let all = Self.allCases
    return all[(all.firstIndex(of: self)! + 1) % all.count]
  }
}

/// What an annotation draws, in display-local points.
public enum AnnotationShape: Hashable, Sendable, Codable {
  case arrow(from: Point, to: Point)
  case box(Rect)
  case highlight(Rect)
  case marker(center: Point, number: Int)
  case text(origin: Point, string: String)
  case redact(Rect)
}

/// Sizes the canvas draws marks at, shared by hit-testing and bounds.
public enum MarkMetrics {
  public static let markerRadius = 12.0
  public static let textFontSize = 16.0
  public static let textLineHeight = 20.0
  public static let textAdvance = 0.6
}

extension AnnotationShape {
  /// The smallest rectangle that covers the drawn mark.
  public var bounds: Rect {
    switch self {
    case .arrow(let from, let to): Rect(corner: from, corner: to)
    case .box(let rect), .highlight(let rect), .redact(let rect): rect
    case .marker(let center, _):
      Rect(
        x: center.x - MarkMetrics.markerRadius, y: center.y - MarkMetrics.markerRadius,
        width: 2 * MarkMetrics.markerRadius, height: 2 * MarkMetrics.markerRadius)
    case .text(let origin, let string):
      Rect(origin: origin, size: Self.textSize(string))
    }
  }

  /// Whether `point` hits the mark, allowing `tolerance` points of slack. A box hits on its outline;
  /// filled marks hit anywhere inside.
  public func contains(_ point: Point, tolerance: Double) -> Bool {
    switch self {
    case .arrow(let from, let to):
      return point.distance(toSegmentFrom: from, to: to) <= tolerance
    case .box(let rect):
      let outer = rect.outset(by: tolerance)
      let inner = rect.outset(by: -tolerance)
      return outer.containsClosed(point) && (inner.isEmpty || !inner.contains(point))
    case .marker(let center, _):
      return point.distance(to: center) <= MarkMetrics.markerRadius + tolerance
    case .highlight, .redact, .text:
      return bounds.outset(by: tolerance).containsClosed(point)
    }
  }

  /// The same mark shifted by `dx`, `dy`.
  public func moved(dx: Double, dy: Double) -> AnnotationShape {
    let shift = { (p: Point) in Point(x: p.x + dx, y: p.y + dy) }
    return switch self {
    case .arrow(let from, let to): .arrow(from: shift(from), to: shift(to))
    case .box(let rect): .box(rect.offset(dx: dx, dy: dy))
    case .highlight(let rect): .highlight(rect.offset(dx: dx, dy: dy))
    case .redact(let rect): .redact(rect.offset(dx: dx, dy: dy))
    case .marker(let center, let number): .marker(center: shift(center), number: number)
    case .text(let origin, let string): .text(origin: shift(origin), string: string)
    }
  }

  /// The same mark fitted to `rect`. Box-like marks take the rectangle; an arrow maps its ends from
  /// the old bounds to the new; a marker or text keeps its size and moves to the new position.
  public func resized(to rect: Rect) -> AnnotationShape {
    switch self {
    case .box: .box(rect)
    case .highlight: .highlight(rect)
    case .redact: .redact(rect)
    case .arrow(let from, let to):
      .arrow(from: bounds.map(from, into: rect), to: bounds.map(to, into: rect))
    case .marker(_, let number): .marker(center: rect.center, number: number)
    case .text(_, let string): .text(origin: rect.origin, string: string)
    }
  }

  static func textSize(_ string: String) -> Size {
    let lines = string.split(separator: "\n", omittingEmptySubsequences: false)
    let longest = lines.map(\.count).max() ?? 0
    return Size(
      width: Double(max(longest, 1)) * MarkMetrics.textFontSize * MarkMetrics.textAdvance,
      height: Double(lines.count) * MarkMetrics.textLineHeight)
  }
}

extension Point {
  func distance(to other: Point) -> Double {
    ((x - other.x) * (x - other.x) + (y - other.y) * (y - other.y)).squareRoot()
  }

  func distance(toSegmentFrom a: Point, to b: Point) -> Double {
    let dx = b.x - a.x, dy = b.y - a.y
    let lengthSquared = dx * dx + dy * dy
    guard lengthSquared > 0 else { return distance(to: a) }
    let t = min(1, max(0, ((x - a.x) * dx + (y - a.y) * dy) / lengthSquared))
    return distance(to: Point(x: a.x + t * dx, y: a.y + t * dy))
  }
}

extension Rect {
  func containsClosed(_ point: Point) -> Bool {
    point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
  }

  func map(_ point: Point, into target: Rect) -> Point {
    let u = width > 0 ? (point.x - minX) / width : 0
    let v = height > 0 ? (point.y - minY) / height : 0
    return Point(x: target.minX + u * target.width, y: target.minY + v * target.height)
  }
}

/// One mark on a shot.
public struct Annotation: Hashable, Sendable, Codable, Identifiable {
  public var id: Int
  public var shape: AnnotationShape
  public var color: MarkColor

  public init(id: Int, shape: AnnotationShape, color: MarkColor) {
    self.id = id
    self.shape = shape
    self.color = color
  }

  public var bounds: Rect { shape.bounds }

  public func contains(_ point: Point, tolerance: Double) -> Bool {
    shape.contains(point, tolerance: tolerance)
  }

  /// The marker number, when this annotation is a marker.
  public var markerNumber: Int? {
    if case .marker(_, let number) = shape { number } else { nil }
  }
}

/// Everything a capture holds: the selection, the marks and the prompt. Reopening a shot restores
/// this as editable objects. OUT-3. The selection is in the display's local points.
public struct Shot: Hashable, Sendable, Codable {
  public var displayID: UInt32
  public var scale: Double
  public var selection: Rect
  public var annotations: [Annotation]
  public var prompt: String
  public var nextAnnotationID: Int

  public init(displayID: UInt32, scale: Double, selection: Rect, annotations: [Annotation] = [], prompt: String = "") {
    self.displayID = displayID
    self.scale = scale
    self.selection = selection
    self.annotations = annotations
    self.prompt = prompt
    self.nextAnnotationID = (annotations.map(\.id).max() ?? 0) + 1
  }

  /// Marker numbers in use, in order.
  public var markerNumbers: [Int] {
    annotations.compactMap(\.markerNumber).sorted()
  }

  /// True when a redaction hides part of the shot, so its frozen pixels must never be shown as they
  /// are. ANN-4.
  public var hasRedactions: Bool {
    annotations.contains { if case .redact = $0.shape { true } else { false } }
  }
}
