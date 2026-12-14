import CoreGraphics
import CoreText
import Foundation
import ShowAndAskCore

/// How marks look, in points, on screen and in the export; the export scale turns them into pixels.
public enum MarkStyle {
  public static let strokeWidth = 3.0
  public static let arrowHeadLength = 16.0
  public static let arrowHeadHalfAngle = Double.pi / 7
  public static let highlightAlpha = 0.35
  public static let markerDiameter = 24.0
  public static let markerFontSize = 13.0
  public static let textBackingPadding = 4.0
  public static let textBackingRadius = 4.0
  public static let textBackingAlpha = 0.55
}

/// Draws one annotation into an export bitmap.
enum AnnotationPainter {
  static func draw(_ annotation: Annotation, in context: CGContext, space: ExportSpace, frozen: FrozenDisplay) {
    let color = MarkPalette.cgColor(annotation.color)
    context.saveGState()
    defer { context.restoreGState() }
    switch annotation.shape {
    case .arrow(let from, let to):
      drawArrow(from: space.point(from), to: space.point(to), color: color, in: context, space: space)
    case .box(let rect):
      context.setStrokeColor(color)
      context.setLineWidth(space.length(MarkStyle.strokeWidth))
      context.setLineJoin(.round)
      context.stroke(space.rect(rect))
    case .highlight(let rect):
      context.setFillColor(MarkPalette.cgColor(annotation.color, alpha: MarkStyle.highlightAlpha))
      context.fill(space.rect(rect))
    case .marker(let center, let number):
      let diameter = space.length(MarkStyle.markerDiameter)
      let font = TextKit.boldSystemFont(size: space.length(MarkStyle.markerFontSize))
      NumberBadge(number: number, diameter: diameter, font: font, ink: MarkPalette.ink(on: annotation.color)).draw(centeredAt: space.point(center), fill: color, in: context)
    case .text(let origin, let string):
      drawText(string, at: space.point(origin), color: color, in: context, space: space)
    case .redact(let rect):
      Redaction.pixelate(rect, in: context, space: space, frozen: frozen)
    }
  }

  private static func drawArrow(from tail: CGPoint, to tip: CGPoint, color: CGColor, in context: CGContext, space: ExportSpace) {
    let dx = tip.x - tail.x, dy = tip.y - tail.y
    let length = hypot(dx, dy)
    guard length > 0 else { return }
    let angle = atan2(dy, dx)
    let headLength = min(space.length(MarkStyle.arrowHeadLength), length)
    let shaftEnd = CGPoint(x: tip.x - cos(angle) * headLength * 0.8, y: tip.y - sin(angle) * headLength * 0.8)
    context.setStrokeColor(color)
    context.setFillColor(color)
    context.setLineWidth(space.length(MarkStyle.strokeWidth))
    context.setLineCap(.round)
    context.strokeLineSegments(between: [tail, shaftEnd])
    let wings = [angle + MarkStyle.arrowHeadHalfAngle, angle - MarkStyle.arrowHeadHalfAngle].map {
      CGPoint(x: tip.x - cos($0) * headLength, y: tip.y - sin($0) * headLength)
    }
    context.move(to: tip)
    context.addLine(to: wings[0])
    context.addLine(to: wings[1])
    context.closePath()
    context.fillPath()
  }

  private static func drawText(_ string: String, at topLeft: CGPoint, color: CGColor, in context: CGContext, space: ExportSpace) {
    let lines = string.split(separator: "\n", omittingEmptySubsequences: false).map {
      TextKit.line(String($0), font: TextKit.boldSystemFont(size: space.length(MarkMetrics.textFontSize)), color: color)
    }
    let lineHeight = lines.map(\.height).max() ?? 0
    let width = lines.map(\.width).max() ?? 0
    let padding = space.length(MarkStyle.textBackingPadding)
    let backing = CGRect(
      x: topLeft.x - padding, y: topLeft.y - lineHeight * Double(lines.count) - padding,
      width: width + 2 * padding, height: lineHeight * Double(lines.count) + 2 * padding)
    let radius = space.length(MarkStyle.textBackingRadius)
    context.addPath(CGPath(roundedRect: backing, cornerWidth: radius, cornerHeight: radius, transform: nil))
    context.setFillColor(CGColor(gray: 0, alpha: MarkStyle.textBackingAlpha))
    context.fillPath()
    for (index, line) in lines.enumerated() {
      line.draw(baselineAt: CGPoint(x: topLeft.x, y: topLeft.y - lineHeight * Double(index) - line.ascent), in: context)
    }
  }
}

/// A filled circle with a number in `ink`, widened into a capsule when the number does not fit. ANN-5, OUT-2.
struct NumberBadge {
  let diameter: CGFloat
  let width: CGFloat
  private let label: TextLine

  init(number: Int, diameter: CGFloat, font: CTFont, ink: CGColor) {
    self.diameter = diameter
    label = TextKit.line(String(number), font: font, color: ink)
    width = max(diameter, label.width + diameter * 0.55)
  }

  func draw(centeredAt center: CGPoint, fill: CGColor, in context: CGContext) {
    let shape = CGRect(x: center.x - width / 2, y: center.y - diameter / 2, width: width, height: diameter)
    context.addPath(CGPath(roundedRect: shape, cornerWidth: diameter / 2, cornerHeight: diameter / 2, transform: nil))
    context.setFillColor(fill)
    context.fillPath()
    let opticalMiddle = (label.ascent - label.descent) / 2
    label.draw(baselineAt: CGPoint(x: center.x - label.width / 2, y: center.y - opticalMiddle), in: context)
  }
}
