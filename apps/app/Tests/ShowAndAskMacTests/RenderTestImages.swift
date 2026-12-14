import CoreGraphics
import Foundation
import ImageIO
import ShowAndAskCore
import ShowAndAskMac

/// Synthetic frozen displays and a pixel reader for the render and output tests.
enum RenderTestImages {
  static let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

  /// A display of `width` × `height` pixels at `scale`, filled with seeded noise so every pixel differs from its neighbors.
  static func noisyDisplay(width: Int, height: Int, scale: Double, seed: UInt64 = 7) -> FrozenDisplay {
    var state = seed
    var bytes = [UInt8](repeating: 255, count: width * height * 4)
    for pixel in 0..<(width * height) {
      for channel in 0..<3 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        bytes[pixel * 4 + channel] = UInt8(truncatingIfNeeded: state >> 56)
      }
    }
    return display(PixelImage(width: width, height: height, bytes: bytes).cgImage(), scale: scale)
  }

  /// A display filled with one flat color, cheap to make at full size.
  static func flatDisplay(width: Int, height: Int, scale: Double) -> FrozenDisplay {
    let context = CGContext(
      data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(CGColor(srgbRed: 0.9, green: 0.92, blue: 0.95, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    return display(context.makeImage()!, scale: scale)
  }

  static func display(_ image: CGImage, scale: Double) -> FrozenDisplay {
    let frame = CGRect(x: 0, y: 0, width: Double(image.width) / scale, height: Double(image.height) / scale)
    return FrozenDisplay(info: DisplayInfo(id: 1, quartzFrame: frame, scale: scale), image: image)
  }
}

/// Opaque RGBA pixels, rows top to bottom, in sRGB.
struct PixelImage {
  let width: Int
  let height: Int
  let bytes: [UInt8]

  init(width: Int, height: Int, bytes: [UInt8]) {
    self.width = width
    self.height = height
    self.bytes = bytes
  }

  init(_ image: CGImage) {
    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    bytes.withUnsafeMutableBytes { raw in
      let context = CGContext(
        data: raw.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
        space: RenderTestImages.sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
      context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    self.init(width: image.width, height: image.height, bytes: bytes)
  }

  init?(png: Data) {
    guard let source = CGImageSourceCreateWithData(png as CFData, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { return nil }
    self.init(image)
  }

  /// The red, green and blue of the pixel at column `x`, row `y` from the top.
  func rgb(_ x: Int, _ y: Int) -> [UInt8] {
    let offset = (y * width + x) * 4
    return Array(bytes[offset..<offset + 3])
  }

  func cgImage() -> CGImage {
    CGImage(
      width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: RenderTestImages.sRGB,
      bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
      provider: CGDataProvider(data: Data(bytes) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
  }
}
