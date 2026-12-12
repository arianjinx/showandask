import Foundation

/// What one display's capture view draws for the current phase. The shell turns it into layers.
/// CAP-4, CAP-8, SEL-1, SEL-3, SEL-4.
public struct OverlayScene: Hashable, Sendable {
  /// Which hint bar to show, if any. CAP-8.
  public enum Hint: Hashable, Sendable {
    case choosing(windowMode: Bool)
    case adjusting
  }

  /// The area left undimmed: the outlined candidate or the selection.
  public var hole: Rect?
  /// The hover outline. CAP-4.
  public var outline: Rect?
  /// The element name and its size in points, above the outline. CAP-4.
  public var label: String?
  /// The hierarchy, outermost first, below the outline. CAP-4.
  public var breadcrumb: String?
  /// The drawn or adjusted selection. SEL-1.
  public var selection: Rect?
  public var handles = false
  public var guides: [SnapGuide] = []
  public var equalPadding = false
  /// Width × height of the selection, in points. SEL-3.
  public var sizeLabel: String?
  /// Where the loupe magnifies, in points. SEL-3.
  public var loupe: Point?
  public var hint: Hint?

  public init() {}

  /// The scene of `display` in `machine`'s phase. Displays other than the active one show only the dim.
  public init(_ machine: OverlayMachine, display: UInt32) {
    switch machine.phase {
    case .choosing(let hover) where hover.display == display:
      hint = .choosing(windowMode: hover.windowMode)
      guard let candidate = hover.pick.current else { return }
      hole = candidate.frame
      outline = candidate.frame
      label = "\(Self.name(of: candidate))  \(Self.size(candidate.frame)) pt"
      let chain = machine.indexes[display]?.breadcrumb(for: candidate) ?? []
      breadcrumb = chain.count > 1 ? chain.map(Self.name(of:)).joined(separator: " › ") : nil
    case .dragging(let drag) where drag.display == display:
      hole = drag.result.rect
      selection = drag.result.rect
      guides = drag.result.guides
      equalPadding = drag.result.equalPadding
      sizeLabel = Self.size(drag.result.rect)
      loupe = machine.display(display).map { Self.clamp(drag.pointer, to: $0.bounds) } ?? drag.pointer
    case .adjusting(let adjust) where adjust.display == display:
      hole = adjust.selection
      selection = adjust.selection
      handles = true
      sizeLabel = Self.size(adjust.selection)
      hint = .adjusting
    default:
      break
    }
  }

  /// A candidate's name, or its kind when it has none.
  public static func name(of candidate: Candidate) -> String {
    guard candidate.name.isEmpty else { return candidate.name }
    switch candidate.source {
    case .window: return "Window"
    case .element: return "Element"
    case .vision: return "Shape"
    }
  }

  /// "320 × 200", with one decimal only where a size falls between whole points.
  public static func size(_ rect: Rect) -> String {
    "\(points(rect.width)) × \(points(rect.height))"
  }

  static func clamp(_ point: Point, to bounds: Rect) -> Point {
    Point(x: min(max(point.x, bounds.minX), bounds.maxX), y: min(max(point.y, bounds.minY), bounds.maxY))
  }

  static func points(_ value: Double) -> String {
    value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
  }
}
