import AppKit
import SnapnoteCore

/// On-screen colors and type for annotations. The export uses the render slice's palette, so the
/// two should share one table once both land.
enum AnnotatePalette {
  static let strokeWidth = 4.0
  static let highlightAlpha = 0.35
  static let textFont = NSFont.systemFont(ofSize: 18, weight: .semibold)
  static let markerFont = NSFont.systemFont(ofSize: 13, weight: .bold)

  static func color(_ color: MarkColor) -> NSColor {
    switch color {
    case .red: .systemRed
    case .yellow: .systemYellow
    case .blue: .systemBlue
    case .green: .systemGreen
    }
  }

  /// The number color on a marker of `color`, chosen for contrast.
  static func onColor(_ color: MarkColor) -> NSColor {
    color == .yellow ? .black : .white
  }

  static func textSize(_ string: String) -> Size {
    let measured = NSAttributedString(string: string.isEmpty ? " " : string, attributes: [.font: textFont]).size()
    return Size(width: ceil(measured.width) + 2, height: ceil(measured.height))
  }
}
