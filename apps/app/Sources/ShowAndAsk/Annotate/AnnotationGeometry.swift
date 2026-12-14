import Foundation
import ShowAndAskCore

/// A grab point on a selected annotation. ANN-3.
enum AnnotationHandle: Hashable, Sendable {
  case start, end
  case corner(horizontal: Edge, vertical: Edge)

  static let corners: [AnnotationHandle] = [
    .corner(horizontal: .left, vertical: .top), .corner(horizontal: .right, vertical: .top),
    .corner(horizontal: .left, vertical: .bottom), .corner(horizontal: .right, vertical: .bottom),
  ]
}

/// Hit testing, moving and resizing annotations, in display-local points. ANN-3.
enum AnnotationGeometry {
  static let markerDiameter = 24.0
  static let markerDigitWidth = 8.0
  static let hitSlop = 6.0

  static func markerSize(number: Int) -> Size {
    let digits = String(number).count
    return Size(width: markerDiameter + Double(max(0, digits - 1)) * markerDigitWidth, height: markerDiameter)
  }

  static func bounds(of shape: AnnotationShape, textSize: (String) -> Size) -> Rect {
    switch shape {
    case .arrow(let from, let to): Rect(corner: from, corner: to)
    case .box(let rect), .highlight(let rect), .redact(let rect): rect
    case .marker(let center, let number):
      centered(markerSize(number: number), at: center)
    case .text(let origin, let string): Rect(origin: origin, size: textSize(string))
    }
  }

  /// The topmost annotation under `point`, if any.
  static func hit(_ point: Point, in annotations: [Annotation], textSize: (String) -> Size) -> Int? {
    annotations.last { annotation in
      if case .arrow(let from, let to) = annotation.shape {
        return distance(from: point, toSegment: from, to) <= hitSlop
      }
      return bounds(of: annotation.shape, textSize: textSize).outset(by: hitSlop / 2).contains(point)
    }?.id
  }

  static func moved(_ shape: AnnotationShape, dx: Double, dy: Double) -> AnnotationShape {
    func shift(_ p: Point) -> Point { Point(x: p.x + dx, y: p.y + dy) }
    return switch shape {
    case .arrow(let from, let to): .arrow(from: shift(from), to: shift(to))
    case .box(let rect): .box(rect.offset(dx: dx, dy: dy))
    case .highlight(let rect): .highlight(rect.offset(dx: dx, dy: dy))
    case .redact(let rect): .redact(rect.offset(dx: dx, dy: dy))
    case .marker(let center, let number): .marker(center: shift(center), number: number)
    case .text(let origin, let string): .text(origin: shift(origin), string: string)
    }
  }

  static func handles(of shape: AnnotationShape) -> [(AnnotationHandle, Point)] {
    switch shape {
    case .arrow(let from, let to): [(.start, from), (.end, to)]
    case .box(let rect), .highlight(let rect), .redact(let rect):
      AnnotationHandle.corners.map { ($0, corner($0, of: rect)) }
    case .marker, .text: []
    }
  }

  static func resized(_ shape: AnnotationShape, dragging handle: AnnotationHandle, to point: Point) -> AnnotationShape {
    switch (shape, handle) {
    case (.arrow(_, let to), .start): .arrow(from: point, to: to)
    case (.arrow(let from, _), .end): .arrow(from: from, to: point)
    case (.box(let rect), .corner): .box(Rect(corner: opposite(handle, of: rect), corner: point))
    case (.highlight(let rect), .corner): .highlight(Rect(corner: opposite(handle, of: rect), corner: point))
    case (.redact(let rect), .corner): .redact(Rect(corner: opposite(handle, of: rect), corner: point))
    default: shape
    }
  }

  /// The shape a drag from `start` to `end` draws with a drag tool, or nil for click tools.
  static func shape(for tool: Tool, from start: Point, to end: Point) -> AnnotationShape? {
    switch tool {
    case .arrow: .arrow(from: start, to: end)
    case .box: .box(Rect(corner: start, corner: end))
    case .highlight: .highlight(Rect(corner: start, corner: end))
    case .redact: .redact(Rect(corner: start, corner: end))
    case .marker, .text: nil
    }
  }

  static func clamp(_ point: Point, to rect: Rect) -> Point {
    Point(x: min(max(point.x, rect.minX), rect.maxX), y: min(max(point.y, rect.minY), rect.maxY))
  }

  static func distance(from a: Point, to b: Point) -> Double {
    hypot(a.x - b.x, a.y - b.y)
  }

  private static func centered(_ size: Size, at center: Point) -> Rect {
    Rect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
  }

  private static func corner(_ handle: AnnotationHandle, of rect: Rect) -> Point {
    guard case .corner(let horizontal, let vertical) = handle else { return rect.center }
    return Point(x: rect.value(of: horizontal), y: rect.value(of: vertical))
  }

  private static func opposite(_ handle: AnnotationHandle, of rect: Rect) -> Point {
    guard case .corner(let horizontal, let vertical) = handle else { return rect.center }
    return Point(x: horizontal == .left ? rect.maxX : rect.minX, y: vertical == .top ? rect.maxY : rect.minY)
  }

  private static func distance(from p: Point, toSegment a: Point, _ b: Point) -> Double {
    let dx = b.x - a.x, dy = b.y - a.y
    let lengthSquared = dx * dx + dy * dy
    guard lengthSquared > 0 else { return distance(from: p, to: a) }
    let t = min(max(((p.x - a.x) * dx + (p.y - a.y) * dy) / lengthSquared, 0), 1)
    return distance(from: p, to: Point(x: a.x + t * dx, y: a.y + t * dy))
  }
}

/// The size label beside the selection: `520 × 360 · @2x`. ANN-7.
enum SizeLabel {
  /// Clear of the 8 pt band where the corner and sides resize, so the pill never hides a resize grab.
  static let inset = 12.0

  static func text(for selection: Rect, scale: Double) -> String {
    "\(points(selection.width)) × \(points(selection.height)) · @\(points(scale))x"
  }

  /// The first spot clear of the toolbar and the panel: inside the selection's bottom-right corner, then its
  /// other inside corners, then just above or below its right end. The toolbar and the panel dock inside a
  /// selection that fills the display, so a fixed corner could sit under them. With every spot blocked, the
  /// pill sits inside the right edge just above the lowest chrome it would hit.
  static func origin(size: Size, selection: Rect, toolbar: Rect, panel: Rect, display: Rect) -> Point {
    let chrome = [toolbar, panel].map { $0.outset(by: Docking.gap / 2) }
    let free = { (spot: Rect) in display.contains(spot) && chrome.allSatisfy { spot.intersection($0) == nil } }
    let fitsInside = selection.width >= size.width + 2 * inset && selection.height >= size.height + 2 * inset
    let left = selection.minX + inset, right = selection.maxX - size.width - inset
    let top = selection.minY + inset, bottom = selection.maxY - size.height - inset
    let inside = fitsInside ? [(right, bottom), (right, top), (left, bottom), (left, top)] : []
    let outside = [
      (selection.maxX - size.width, selection.minY - Docking.gap - size.height),
      (selection.maxX - size.width, selection.maxY + Docking.gap),
    ]
    let spots = (inside + outside).map { Rect(x: $0.0, y: $0.1, width: size.width, height: size.height) }
    if let spot = spots.first(where: free) { return spot.origin }
    let blocking = chrome.filter { $0.minY > selection.minY }.map(\.minY).min() ?? selection.maxY
    let x = min(max(display.minX, right), display.maxX - size.width)
    let y = min(max(display.minY, blocking - size.height - Docking.gap / 2), display.maxY - size.height)
    return Point(x: x, y: y)
  }

  private static func points(_ value: Double) -> String {
    value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
  }
}

/// Undo restores marks and selection. The prompt comes back too only when the markers changed,
/// so undoing a box never erases text typed after it. ANN-2, ANN-5.
enum UndoRestore {
  static func restoring(_ restored: Shot, over current: Shot) -> Shot {
    var shot = restored
    if restored.markerNumbers == current.markerNumbers { shot.prompt = current.prompt }
    return shot
  }
}
