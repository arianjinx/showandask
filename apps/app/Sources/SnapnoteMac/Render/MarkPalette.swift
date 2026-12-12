import CoreGraphics
import SnapnoteCore

/// The one set of annotation colors, shared by the on-screen canvas and every export. ANN-2.
public enum MarkPalette {
  /// The sRGB color of `color`, opaque.
  public static func cgColor(_ color: MarkColor) -> CGColor {
    cgColor(color, alpha: 1)
  }

  /// The sRGB color of `color` at `alpha`.
  public static func cgColor(_ color: MarkColor, alpha: Double) -> CGColor {
    let (red, green, blue) = components(color)
    return CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
  }

  /// The number color on a marker of `color`: black on yellow, white on the rest, for contrast.
  public static func ink(on color: MarkColor) -> CGColor {
    color == .yellow ? CGColor(gray: 0, alpha: 1) : CGColor(gray: 1, alpha: 1)
  }

  private static func components(_ color: MarkColor) -> (Double, Double, Double) {
    switch color {
    case .red: (1.00, 0.23, 0.19)
    case .yellow: (1.00, 0.78, 0.00)
    case .blue: (0.00, 0.48, 1.00)
    case .green: (0.20, 0.78, 0.35)
    }
  }
}
