import CoreGraphics
import Foundation
import ImageIO
import SnapnoteCore
import UniformTypeIdentifiers

/// How a shot is flattened. SET-3.
public struct RenderOptions: Hashable, Sendable {
  public var exportScale: Double
  public var caption: Bool

  public init(exportScale: Double, caption: Bool) {
    self.exportScale = exportScale
    self.caption = caption
  }

  /// The options the settings ask for: the export scale, and the caption bar when Burn the prompt is on.
  public init(_ settings: AppSettings) {
    self.init(exportScale: Double(settings.exportScale.rawValue), caption: settings.burnPrompt)
  }
}

/// Flattens a shot into one image: the crop from the frozen display, the annotations, destructive
/// redaction and the caption bar. OUT-1, OUT-2, ANN-4. Core Graphics and Core Text only, so it is
/// safe on any thread.
public enum ShotRenderer {
  /// The flattened image. Its width in pixels is the selection width × `options.exportScale`.
  public static func render(_ shot: Shot, from frozen: FrozenDisplay, options: RenderOptions) -> CGImage? {
    guard let (width, imageHeight) = pixelSize(of: shot, options: options) else { return nil }
    let caption = options.caption ? CaptionBar(shot: shot, width: width, scale: options.exportScale) : nil
    let captionHeight = caption?.height ?? 0
    let colorSpace = outputColorSpace(of: frozen.image)
    guard
      let context = CGContext(
        data: nil, width: width, height: imageHeight + captionHeight, bitsPerComponent: 8, bytesPerRow: 0,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    let space = ExportSpace(
      selection: shot.selection, scale: options.exportScale, imageFrame: CGRect(x: 0, y: captionHeight, width: width, height: imageHeight))
    drawCrop(of: frozen, in: context, space: space)
    for annotation in shot.annotations {
      AnnotationPainter.draw(annotation, in: context, space: space, frozen: frozen)
    }
    caption?.draw(in: context)
    return context.makeImage()
  }

  /// The width and height in pixels of the shot's image, without the caption bar, or nil when the
  /// selection is too small to make one pixel. A nil size means `render` returns nil.
  public static func pixelSize(of shot: Shot, options: RenderOptions) -> (width: Int, height: Int)? {
    guard !shot.selection.isEmpty, options.exportScale > 0 else { return nil }
    let width = Int((shot.selection.width * options.exportScale).rounded())
    let height = Int((shot.selection.height * options.exportScale).rounded())
    guard width > 0, height > 0 else { return nil }
    return (width, height)
  }

  /// The image encoded as PNG with ImageIO.
  public static func png(_ image: CGImage) -> Data? {
    let data = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { return nil }
    return data as Data
  }

  private static func drawCrop(of frozen: FrozenDisplay, in context: CGContext, space: ExportSpace) {
    guard let crop = frozen.sourcePixels(of: space.selection) else { return }
    context.saveGState()
    context.interpolationQuality = .high
    context.setBlendMode(.copy)
    context.draw(crop.image, in: space.rect(crop.points))
    context.restoreGState()
  }

  private static func outputColorSpace(of image: CGImage) -> CGColorSpace {
    if let space = image.colorSpace, space.model == .rgb { return space }
    return CGColorSpace(name: CGColorSpace.sRGB)!
  }
}

/// Maps display-local points into the export bitmap: pixels, origin bottom-left, as Core Graphics draws.
struct ExportSpace {
  let selection: Rect
  let scale: Double
  let imageFrame: CGRect

  func length(_ points: Double) -> CGFloat { points * scale }

  func point(_ local: Point) -> CGPoint {
    CGPoint(x: (local.x - selection.minX) * scale, y: imageFrame.maxY - (local.y - selection.minY) * scale)
  }

  func rect(_ local: Rect) -> CGRect {
    CGRect(
      x: (local.minX - selection.minX) * scale, y: imageFrame.maxY - (local.maxY - selection.minY) * scale,
      width: local.width * scale, height: local.height * scale)
  }

  /// The display-local rectangle a bitmap rectangle covers.
  func local(_ pixels: CGRect) -> Rect {
    Rect(
      x: selection.minX + pixels.minX / scale, y: selection.minY + (imageFrame.maxY - pixels.maxY) / scale,
      width: pixels.width / scale, height: pixels.height / scale)
  }
}

extension FrozenDisplay {
  /// The frozen pixels under `local`, cut on the device pixel grid, with the points they cover.
  func sourcePixels(of local: Rect) -> (image: CGImage, points: Rect)? {
    let scale = info.scale
    let wanted = CGRect(x: local.minX * scale, y: local.minY * scale, width: local.width * scale, height: local.height * scale)
    let pixels = wanted.integral.intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
    guard !pixels.isEmpty, let cropped = image.cropping(to: pixels) else { return nil }
    let points = Rect(x: pixels.minX / scale, y: pixels.minY / scale, width: pixels.width / scale, height: pixels.height / scale)
    return (cropped, points)
  }
}
