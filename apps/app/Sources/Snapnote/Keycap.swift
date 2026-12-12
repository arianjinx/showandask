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
  /// An SF Symbol as an inline attachment sized to `font`, tinted with `ink`.
  static func symbol(_ name: String, font: NSFont, ink: NSColor = .labelColor, palette: [NSColor]? = nil) -> NSAttributedString {
    let configuration = NSImage.SymbolConfiguration(pointSize: font.pointSize, weight: .medium)
      .applying(.init(paletteColors: palette ?? [ink]))
    guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(configuration) else {
      return NSAttributedString()
    }
    let attachment = NSTextAttachment()
    attachment.image = image
    attachment.bounds = CGRect(x: 0, y: (font.capHeight - image.size.height) / 2, width: image.size.width, height: image.size.height)
    return NSAttributedString(attachment: attachment)
  }
}
