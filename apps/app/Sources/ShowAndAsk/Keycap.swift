import AppKit

/// A key drawn as a small rounded chip, such as `esc` or `⌥⏎`. The overlay, the prompt panel and
/// the thumbnail all use it, so every key hint looks the same. The fill follows the appearance of
/// the view that shows the image.
enum Keycap {
  private static let height: CGFloat = 16
  private static let corner: CGFloat = 4

  static func image(_ key: String, fontSize: CGFloat = 11, ink: NSColor = .labelColor) -> NSImage {
    let font = NSFont.systemFont(ofSize: fontSize, weight: .medium)
    let attributes: [NSAttributedString.Key: Any] = [.font: font]
    let text = (key as NSString).size(withAttributes: attributes)
    let size = NSSize(width: max(height, ceil(text.width) + 10), height: height)
    let image = NSImage(size: size, flipped: false) { rect in
      ink.withAlphaComponent(0.16).setFill()
      NSBezierPath(roundedRect: rect, xRadius: corner, yRadius: corner).fill()
      let drawn: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: ink]
      (key as NSString).draw(
        at: NSPoint(x: (rect.width - text.width) / 2, y: (rect.height - text.height) / 2), withAttributes: drawn)
      return true
    }
    image.accessibilityDescription = key
    return image
  }

  /// The chip as an inline attachment that sits on the text baseline.
  static func attributed(_ key: String, font: NSFont, ink: NSColor = .labelColor) -> NSAttributedString {
    let attachment = NSTextAttachment()
    let chip = image(key, fontSize: max(font.pointSize - 1, 9), ink: ink)
    attachment.image = chip
    attachment.bounds = CGRect(x: 0, y: (font.capHeight - chip.size.height) / 2, width: chip.size.width, height: chip.size.height)
    return NSAttributedString(attachment: attachment)
  }
}

extension Keycap {
  /// A glyph as an inline attachment sized to `font`, in `ink`. `mark` fills the cutout of a filled glyph,
  /// so its inner mark stays readable on any background.
  static func glyph(
    _ glyph: Glyph, font: NSFont, size: CGFloat? = nil, ink: NSColor = .labelColor, filled: Bool = false, mark: NSColor? = nil
  ) -> NSAttributedString {
    let side = size ?? (font.pointSize * 1.2).rounded()
    let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
      if let mark {
        tinted(mark, rect) {
          glyph.draw(in: rect, filled: true)
          glyph.draw(in: rect)
        }
      }
      tinted(ink, rect) { glyph.draw(in: rect, filled: filled) }
      return true
    }
    let attachment = NSTextAttachment()
    attachment.image = image
    attachment.bounds = CGRect(x: 0, y: (font.capHeight - side) / 2, width: side, height: side)
    return NSAttributedString(attachment: attachment)
  }

  private static func tinted(_ color: NSColor, _ rect: NSRect, _ draw: () -> Void) {
    guard let context = NSGraphicsContext.current?.cgContext else { return }
    context.beginTransparencyLayer(auxiliaryInfo: nil)
    draw()
    color.set()
    rect.fill(using: .sourceAtop)
    context.endTransparencyLayer()
  }
}
