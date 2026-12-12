import CoreGraphics
import CoreText
import Foundation
import SnapnoteCore

/// The dark bar under the image with a PROMPT label and every prompt line, wrapped, never truncated.
/// Lines that start with a marker number carry a badge in that marker's color. OUT-2, section 11.
struct CaptionBar {
  private struct Row {
    let badge: (badge: NumberBadge, color: CGColor)?
    let frame: CTFrame
    let firstLineHeight: CGFloat
    let height: CGFloat
  }

  private enum Style {
    static let background = CGColor(srgbRed: 0.11, green: 0.11, blue: 0.12, alpha: 1)
    static let text = CGColor(gray: 0.93, alpha: 1)
    static let label = CGColor(gray: 0.6, alpha: 1)
    static let unmatchedMarker = CGColor(gray: 0.45, alpha: 1)
    static let paddingEm = 1.0
    static let labelSizeEm = 0.72
    static let labelKernEm = 0.08
    static let labelGapEm = 0.55
    static let rowGapEm = 0.35
    static let badgeDiameterEm = 1.35
    static let badgeGapEm = 0.5
  }

  let height: Int
  private let width: Int
  private let em: CGFloat
  private let label: TextLine
  private let padding: CGFloat
  private let rows: [Row]

  /// The bar for `shot` at `width` pixels, or nil when the prompt is blank.
  init?(shot: Shot, width: Int) {
    let lines = CaptionText.lines(of: shot.prompt)
    guard !lines.isEmpty else { return nil }
    let em = CaptionMetrics.fontPixels(imageWidth: width)
    let markerColors = CaptionText.markerColors(in: shot)
    self.width = width
    self.em = em
    padding = em * Style.paddingEm
    label = TextKit.line(
      "PROMPT", font: TextKit.boldSystemFont(size: em * Style.labelSizeEm), color: Style.label, kern: em * Style.labelKernEm)
    let textWidth = CGFloat(width) - 2 * padding
    rows = lines.map { Self.row(for: $0, em: em, textWidth: textWidth, markerColors: markerColors) }
    let rowsHeight = rows.map(\.height).reduce(0, +) + em * Style.rowGapEm * CGFloat(rows.count - 1)
    height = Int((2 * padding + label.height + em * Style.labelGapEm + rowsHeight).rounded(.up))
  }

  /// Draws the bar across the bottom `height` pixels of `context`.
  func draw(in context: CGContext) {
    context.saveGState()
    defer { context.restoreGState() }
    context.setFillColor(Style.background)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    var top = CGFloat(height) - padding
    label.draw(baselineAt: CGPoint(x: padding, y: top - label.ascent), in: context)
    top -= label.height + em * Style.labelGapEm
    for row in rows {
      if let (badge, color) = row.badge {
        badge.draw(centeredAt: CGPoint(x: padding + badge.width / 2, y: top - row.firstLineHeight / 2), fill: color, in: context)
      }
      context.saveGState()
      context.textMatrix = .identity
      context.translateBy(x: 0, y: top - row.height)
      CTFrameDraw(row.frame, context)
      context.restoreGState()
      top -= row.height + em * Style.rowGapEm
    }
  }

  private static func row(for line: PromptLine, em: CGFloat, textWidth: CGFloat, markerColors: [Int: MarkColor]) -> Row {
    let badge = line.marker.map { number in
      (
        badge: NumberBadge(number: number, diameter: em * Style.badgeDiameterEm, font: TextKit.boldSystemFont(size: em * 0.75)),
        color: markerColors[number].map { MarkPalette.cgColor($0) } ?? Style.unmatchedMarker
      )
    }
    let indent = badge.map { $0.badge.width + em * Style.badgeGapEm } ?? 0
    let text = TextKit.attributed(line.text.isEmpty ? " " : line.text, font: TextKit.systemFont(size: em), color: Style.text)
    let framesetter = CTFramesetterCreateWithAttributedString(text)
    let available = CGSize(width: textWidth - indent, height: .greatestFiniteMagnitude)
    let fitted = CTFramesetterSuggestFrameSizeWithConstraints(framesetter, CFRange(), nil, available, nil)
    let textHeight = fitted.height.rounded(.up)
    let path = CGPath(rect: CGRect(x: em * Style.paddingEm + indent, y: 0, width: available.width, height: textHeight), transform: nil)
    let frame = CTFramesetterCreateFrame(framesetter, CFRange(), path, nil)
    let firstLine = TextKit.line("Ag", font: TextKit.systemFont(size: em), color: Style.text)
    let minimumHeight = max(firstLine.height, badge?.badge.diameter ?? 0)
    return Row(badge: badge, frame: frame, firstLineHeight: firstLine.height, height: max(textHeight, minimumHeight))
  }
}

/// The caption's view of the prompt: its lines with their markers, and the marker colors on the shot.
enum CaptionText {
  /// The prompt's lines, trailing blank lines dropped; empty when the prompt is blank.
  static func lines(of prompt: String) -> [PromptLine] {
    var lines = PromptComposer.lines(of: prompt).map { $0.marker == nil ? parsed($0.text) : $0 }
    while let last = lines.last, last.marker == nil, last.text.allSatisfy(\.isWhitespace) { lines.removeLast() }
    return lines
  }

  static func markerColors(in shot: Shot) -> [Int: MarkColor] {
    var colors: [Int: MarkColor] = [:]
    for annotation in shot.annotations {
      if case .marker(_, let number) = annotation.shape { colors[number] = annotation.color }
    }
    return colors
  }

  /// The `<n>. ` prefix of PromptComposer's contract, read here too while the Core parser is a stub.
  private static func parsed(_ text: String) -> PromptLine {
    let digits = text.prefix { $0.isASCII && $0.isNumber }
    let rest = text.dropFirst(digits.count)
    guard !digits.isEmpty, rest.hasPrefix(". "), let number = Int(digits) else { return PromptLine(marker: nil, text: text) }
    return PromptLine(marker: number, text: String(rest.dropFirst(2)))
  }
}
