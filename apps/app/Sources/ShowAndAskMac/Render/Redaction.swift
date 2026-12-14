import CoreGraphics
import Foundation
import ShowAndAskCore

/// Destructive redaction: the region is replaced by a mosaic that keeps only its mean color, so no
/// original pixel is drawn into the export, whatever was painted before it. ANN-4, T4.3.
public enum Redaction {
  /// The side of one pixelation block, in points.
  public static let blockPoints = 10.0
  private static let shadeSteps = 7
  private static let shadeStride = 6

  static func pixelate(_ region: Rect, in context: CGContext, space: ExportSpace, frozen: FrozenDisplay) {
    guard let local = region.intersection(space.selection) else { return }
    let target = space.rect(local).integral.intersection(space.imageFrame)
    guard !target.isEmpty, let source = frozen.sourcePixels(of: space.local(target)) else { return }
    let blockPixels = space.length(blockPoints)
    let columns = max(1, Int((target.width / blockPixels).rounded(.up)))
    let rows = max(1, Int((target.height / blockPixels).rounded(.up)))
    guard let blocks = mosaic(of: source.image, columns: columns, rows: rows) else { return }
    context.saveGState()
    context.setShouldAntialias(false)
    context.interpolationQuality = .none
    context.setBlendMode(.copy)
    context.draw(blocks, in: target)
    context.restoreGState()
  }

  /// A `columns` × `rows` image of the source's mean color, each block lightened or darkened by a
  /// fixed pattern of its position. It looks pixelated, yet nothing in it depends on where any color
  /// sat, so text under it cannot be rebuilt the way per-block averages let a known font be matched.
  public static func mosaic(of image: CGImage, columns: Int, rows: Int) -> CGImage? {
    guard let pixels = RGBABuffer(image) else { return nil }
    var sums = [Int](repeating: 0, count: 4)
    for (index, byte) in pixels.bytes.enumerated() { sums[index % 4] += Int(byte) }
    let count = max(1, pixels.width * pixels.height)
    let mean = sums.map { ($0 + count / 2) / count }
    var bytes: [UInt8] = []
    bytes.reserveCapacity(columns * rows * 4)
    for row in 0..<rows {
      for column in 0..<columns {
        let shade = shade(column: column, row: row)
        for channel in 0..<3 { bytes.append(UInt8(min(mean[3], max(0, mean[channel] + shade)))) }
        bytes.append(UInt8(mean[3]))
      }
    }
    return RGBABuffer(width: columns, height: rows, bytes: bytes, colorSpace: pixels.colorSpace).image()
  }

  private static func shade(column: Int, row: Int) -> Int {
    let hash = (column &* 73_856_093) ^ (row &* 19_349_663)
    return ((hash % shadeSteps + shadeSteps) % shadeSteps - shadeSteps / 2) * shadeStride
  }
}

/// Premultiplied RGBA bytes, rows top to bottom.
struct RGBABuffer {
  let width: Int
  let height: Int
  var bytes: [UInt8]
  let colorSpace: CGColorSpace

  init(width: Int, height: Int, bytes: [UInt8], colorSpace: CGColorSpace) {
    self.width = width
    self.height = height
    self.bytes = bytes
    self.colorSpace = colorSpace
  }

  init?(_ image: CGImage) {
    let space = image.colorSpace.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpace(name: CGColorSpace.sRGB)!
    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    let drawn = bytes.withUnsafeMutableBytes { raw -> Bool in
      guard
        let context = CGContext(
          data: raw.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
          bytesPerRow: image.width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      else { return false }
      context.setBlendMode(.copy)
      context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
      return true
    }
    guard drawn else { return nil }
    self.init(width: image.width, height: image.height, bytes: bytes, colorSpace: space)
  }

  func image() -> CGImage? {
    guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
    return CGImage(
      width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: colorSpace,
      bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider, decode: nil,
      shouldInterpolate: false, intent: .defaultIntent)
  }
}
