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
    switch self {
    case .red: .yellow
    case .yellow: .blue
    case .blue: .green
    case .green: .red
    }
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

/// Sizes the canvas and the renderer draw marks at.
public enum MarkMetrics {
  public static let textFontSize = 16.0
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
