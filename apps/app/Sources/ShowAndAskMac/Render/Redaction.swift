import CoreGraphics
import Foundation
import ShowAndAskCore

/// Destructive redaction: the region is replaced by block averages of the frozen source pixels, so no
/// original pixel is drawn into the export, whatever was painted before it. ANN-4, T4.3.
enum Redaction {
  /// The side of one pixelation block, in points.
  static let blockPoints = 10.0

  static func pixelate(_ region: Rect, in context: CGContext, space: ExportSpace, frozen: FrozenDisplay) {
    guard let local = region.intersection(space.selection) else { return }
    let target = space.rect(local).integral.intersection(space.imageFrame)
    guard !target.isEmpty, let source = frozen.sourcePixels(of: space.local(target)) else { return }
    let blockPixels = space.length(blockPoints)
    let columns = max(1, Int((target.width / blockPixels).rounded(.up)))
    let rows = max(1, Int((target.height / blockPixels).rounded(.up)))
    guard let blocks = blockAverages(of: source.image, columns: columns, rows: rows) else { return }
    context.saveGState()
    context.setShouldAntialias(false)
    context.interpolationQuality = .none
    context.setBlendMode(.copy)
    context.draw(blocks, in: target)
    context.restoreGState()
  }

  /// A `columns` × `rows` image where each pixel is the mean of the source pixels its block covers.
  static func blockAverages(of image: CGImage, columns: Int, rows: Int) -> CGImage? {
    let width = image.width, height = image.height
    guard let pixels = RGBABuffer(image) else { return nil }
    var sums = [Double](repeating: 0, count: columns * rows * 4)
    var counts = [Double](repeating: 0, count: columns * rows)
    for y in 0..<height {
      let row = min(rows - 1, y * rows / height)
      for x in 0..<width {
        let block = row * columns + min(columns - 1, x * columns / width)
        let offset = (y * width + x) * 4
        for channel in 0..<4 { sums[block * 4 + channel] += Double(pixels.bytes[offset + channel]) }
        counts[block] += 1
      }
    }
    let averaged = sums.indices.map { UInt8((sums[$0] / max(1, counts[$0 / 4])).rounded()) }
    return RGBABuffer(width: columns, height: rows, bytes: averaged, colorSpace: pixels.colorSpace).image()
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
