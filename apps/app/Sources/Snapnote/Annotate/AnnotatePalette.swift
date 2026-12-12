import AppKit
import SnapnoteCore
import SnapnoteMac

/// On-screen type for annotations, and the export's colors, so the screen matches the PNG.
enum AnnotatePalette {
  static let strokeWidth = MarkStyle.strokeWidth
  static let highlightAlpha = MarkStyle.highlightAlpha
  static let textFont = NSFont.systemFont(ofSize: MarkMetrics.textFontSize, weight: .semibold)
  static let markerFont = NSFont.systemFont(ofSize: MarkStyle.markerFontSize, weight: .bold)

  static func color(_ color: MarkColor) -> NSColor {
    NSColor(cgColor: MarkPalette.cgColor(color)) ?? .systemRed
  }

  /// The number color on a marker of `color`, chosen for contrast.
  static func onColor(_ color: MarkColor) -> NSColor {
    NSColor(cgColor: MarkPalette.ink(on: color)) ?? .white
  }

  static func textSize(_ string: String) -> Size {
    let measured = NSAttributedString(string: string.isEmpty ? " " : string, attributes: [.font: textFont]).size()
    return Size(width: ceil(measured.width) + 2, height: ceil(measured.height))
  }
}
