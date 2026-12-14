import AppKit
import CoreGraphics
import ShowAndAskCore

/// An image on the clipboard, laid on a blank display so it can be marked up like a capture. Reading
/// the clipboard needs no permission, so this works before Screen Recording is allowed.
public enum CopiedImage {
  /// The canvas around the image: a neutral gray the overlay dims further.
  private static let backdrop = CGColor(srgbRed: 0.16, green: 0.16, blue: 0.17, alpha: 1)

  public static func isAvailable(on pasteboard: NSPasteboard = .general) -> Bool {
    pasteboard.canReadObject(forClasses: [NSImage.self], options: nil)
  }

  public static func read(from pasteboard: NSPasteboard = .general) -> CGImage? {
    NSImage(pasteboard: pasteboard)?.cgImage(forProposedRect: nil, context: nil, hints: nil)
  }

  /// `image` centered on a blank copy of `info`, and the rectangle it covers in display-local points.
  public static func frozen(_ image: CGImage, on info: DisplayInfo) -> (display: FrozenDisplay, selection: Rect)? {
    let pixels = info.pixelSize
    let placed = CopiedImageLayout.place(
      pixelWidth: image.width, pixelHeight: image.height, in: info.localBounds, grid: info.grid)
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
        data: nil, width: pixels.width, height: pixels.height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    else { return nil }
    context.setFillColor(backdrop)
    context.fill(CGRect(x: 0, y: 0, width: pixels.width, height: pixels.height))
    context.interpolationQuality = .high
    let scale = info.scale
    context.draw(image, in: CGRect(
      x: placed.minX * scale, y: Double(pixels.height) - placed.maxY * scale,
      width: placed.width * scale, height: placed.height * scale))
    guard let canvas = context.makeImage() else { return nil }
    return (FrozenDisplay(info: info, image: canvas), placed)
  }
}
