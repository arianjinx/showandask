import CoreGraphics
import Foundation
import SnapnoteCore

/// How a shot is flattened. SET-3.
public struct RenderOptions: Hashable, Sendable {
  public var exportScale: Double
  public var caption: Bool

  public init(exportScale: Double, caption: Bool) {
    self.exportScale = exportScale
    self.caption = caption
  }
}

/// Flattens a shot into one image: the crop from the frozen display, the annotations, destructive
/// redaction and the caption bar. OUT-1, OUT-2, ANN-4.
public enum ShotRenderer {
  public static func render(_ shot: Shot, from frozen: FrozenDisplay, options: RenderOptions) -> CGImage? {
    nil
  }

  public static func png(_ image: CGImage) -> Data? { nil }
}
