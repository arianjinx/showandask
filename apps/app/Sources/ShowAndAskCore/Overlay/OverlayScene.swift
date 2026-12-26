import Foundation

/// One key of a hint bar and what it does. CAP-8.
public struct HintItem: Hashable, Sendable {
  public let key: String
  public let action: String

  public init(_ key: String, _ action: String) {
    self.key = key
    self.action = action
  }
}

extension OverlayScene.Hint {
  /// The keys the bar lists, in order. CAP-8, SEL-2. After release the arrows nudge the selection, so the
  /// drag bar leaves them out.
  public var items: [HintItem] {
    switch self {
    case .choosing(windowMode: false, let paddingOn):
      [HintItem("⏎", "Take element"), HintItem("⌘ click", "Whole window"), HintItem("drag", "Draw area"),
       HintItem("↑↓", "Outer or inner"), Self.padding(paddingOn), HintItem("esc", "Cancel")]
    case .choosing(windowMode: true, let paddingOn):
      [HintItem("⏎", "Take window"), HintItem("drag", "Draw area"), HintItem("Space", "Element mode"),
       Self.padding(paddingOn), HintItem("esc", "Cancel")]
    case .dragging:
      [HintItem("⇧", "Square"), HintItem("⌥", "From center"), HintItem("Space", "Move"),
       HintItem("⌘", "No snapping"), HintItem("esc", "Cancel")]
    }
  }

  /// P names what pressing it does next: add padding to the tight crop, or take it away again. CAP-6.
  static func padding(_ on: Bool) -> HintItem {
    HintItem("P", on ? "No padding" : "Add padding")
  }
}

/// What one display's capture view draws for the current phase. The shell turns it into layers.
/// CAP-4, CAP-8, SEL-1, SEL-3.
public struct OverlayScene: Hashable, Sendable {
  /// Which hint bar to show, if any. CAP-8.
  public enum Hint: Hashable, Sendable {
    case choosing(windowMode: Bool, paddingOn: Bool)
    case dragging
  }

  /// The area left undimmed: the outlined candidate or the selection.
  public var hole: Rect?
  /// The hovered candidate's own frame, drawn dashed inside `crop`. CAP-4.
  public var outline: Rect?
  /// What a click takes: the outline alone, or plus padding once P turns it on, clamped to the display
  /// and rounded to its pixel grid. Holding ⌥ previews the other choice. CAP-6.
  public var crop: Rect?
  /// Faint outlines of the other candidates near the hovered one. CAP-4.
  public var neighbors: [Rect] = []
  /// The name and the crop's size in points, above the crop. CAP-4.
  public var label: String?
  /// The chips after `label`: "click", and "⌘ window" over an element while ⌘ would pick the window. CAP-7.
  public var labelChips: [String] = []
  /// The hierarchy, outermost first, below the crop. Empty when there is only one level. CAP-4.
  public var breadcrumb: [String] = []
  /// The selection being drawn. SEL-1.
  public var selection: Rect?
  public var guides: [SnapGuide] = []
  /// True when all four sides sit the same distance from the candidate inside. SEL-1.
  public var equalPadding = false
  /// That distance in pixels, to print beside "Equal padding". SEL-1.
  public var equalPaddingPixels: Int?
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
      hint = .choosing(windowMode: hover.windowMode, paddingOn: machine.paddingOn)
      guard let candidate = hover.pick.current else { return }
      let taken = machine.display(display).map {
        $0.grid.round(Crop.padded(candidate.frame, padding: machine.cropPadding(option: hover.optionHeld), display: $0.bounds))
      } ?? candidate.frame
      hole = taken
      crop = taken
      outline = candidate.frame
      label = "\(Self.name(of: candidate))  \(Self.size(taken)) pt"
      labelChips = candidate.source == .window || hover.windowsOnly ? ["click"] : ["click", "⌘ window"]
      let index = machine.indexes[display]
      neighbors = hover.windowMode ? [] : index?.neighbors(of: candidate) ?? []
      let chain = index?.breadcrumb(for: candidate) ?? []
      breadcrumb = chain.count > 1 ? chain.map(Self.name(of:)) : []
    case .dragging(let drag) where drag.display == display:
      hole = drag.result.rect
      selection = drag.result.rect
      guides = drag.result.guides
      equalPadding = drag.result.equalPadding
      equalPaddingPixels = drag.result.equalPadding ? drag.result.guides.first { $0.reason == .equalPadding }?.distancePixels : nil
      sizeLabel = Self.size(drag.result.rect)
      loupe = machine.display(display).map { Self.clamp(drag.pointer, to: $0.bounds) } ?? drag.pointer
      hint = .dragging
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

  /// "x 980   y 550", the loupe's label. SEL-3.
  public static func coordinates(_ point: Point) -> String {
    "x \(Int(point.x.rounded()))   y \(Int(point.y.rounded()))"
  }

  /// "Equal padding · 20 px", with the distance when it is known. SEL-1.
  public static func equalPaddingLabel(pixels: Int?) -> String {
    pixels.map { "Equal padding · \($0) px" } ?? "Equal padding"
  }

  /// "320 × 200", with one decimal only where a size falls between whole points.
  public static func size(_ rect: Rect) -> String {
    "\(points(rect.width)) × \(points(rect.height))"
  }

  public static func clamp(_ point: Point, to bounds: Rect) -> Point {
    Point(x: min(max(point.x, bounds.minX), bounds.maxX), y: min(max(point.y, bounds.minY), bounds.maxY))
  }

  public static func points(_ value: Double) -> String {
    value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
  }
}
