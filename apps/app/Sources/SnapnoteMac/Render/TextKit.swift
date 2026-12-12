import CoreGraphics
import CoreText
import Foundation

/// One line of Core Text with its measurements in pixels.
struct TextLine {
  let line: CTLine
  let width: CGFloat
  let ascent: CGFloat
  let descent: CGFloat
  let leading: CGFloat

  var height: CGFloat { ascent + descent + leading }

  func draw(baselineAt origin: CGPoint, in context: CGContext) {
    context.textMatrix = .identity
    context.textPosition = origin
    CTLineDraw(line, context)
  }
}

/// System fonts and attributed strings for the export, built with Core Text so they work off the main thread.
enum TextKit {
  static func systemFont(size: CGFloat) -> CTFont {
    CTFontCreateUIFontForLanguage(.system, size, nil)!
  }

  static func boldSystemFont(size: CGFloat) -> CTFont {
    CTFontCreateUIFontForLanguage(.emphasizedSystem, size, nil)!
  }

  static func attributed(_ string: String, font: CTFont, color: CGColor, kern: CGFloat = 0) -> NSAttributedString {
    NSAttributedString(
      string: string,
      attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        NSAttributedString.Key(kCTKernAttributeName as String): kern,
      ])
  }

  static func line(_ string: String, font: CTFont, color: CGColor, kern: CGFloat = 0) -> TextLine {
    let line = CTLineCreateWithAttributedString(attributed(string, font: font, color: color, kern: kern))
    var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
    let width = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)
    return TextLine(line: line, width: width, ascent: ascent, descent: descent, leading: leading)
  }
}
