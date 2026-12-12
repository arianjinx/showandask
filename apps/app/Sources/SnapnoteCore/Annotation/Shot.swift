import Foundation

/// The annotation tools, each with its key. ANN-2.
public enum Tool: String, CaseIterable, Hashable, Sendable, Codable {
  case arrow = "a", box = "r", highlight = "h", marker = "n", text = "t", redact = "b"

  public init?(key: Character) {
    self.init(rawValue: String(key).lowercased())
  }
}

/// The four annotation colors in the order C cycles them. ANN-2.
public enum MarkColor: String, CaseIterable, Hashable, Sendable, Codable {
  case red, yellow, blue, green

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
    annotations.compactMap { if case .marker(_, let n) = $0.shape { n } else { nil } }.sorted()
  }
}
