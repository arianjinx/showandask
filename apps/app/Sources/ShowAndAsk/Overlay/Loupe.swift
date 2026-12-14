import AppKit
import QuartzCore
import ShowAndAskCore

/// A magnifier near the cursor showing the frozen pixels around it, with the cursor's x, y. SEL-3.
/// It crops the frozen image, which shares its pixels, so it never captures or copies the screen.
final class Loupe {
  private static let side: CGFloat = 120
  private static let zoom: CGFloat = 8
  private static let offset: CGFloat = 24
  private static let labelRoom: CGFloat = 24

  let layer = CALayer()
  private let pixels = CALayer()
  private let grid = CAShapeLayer()
  private let reticle = CAShapeLayer()
  private let coordinates = Pill()

  init() {
    layer.bounds = CGRect(x: 0, y: 0, width: Self.side, height: Self.side)
    layer.cornerRadius = Self.side / 2
    layer.masksToBounds = true
    layer.borderWidth = 2
    pixels.frame = layer.bounds
    pixels.magnificationFilter = .nearest
    pixels.contentsGravity = .resize
    reticle.fillColor = nil
    reticle.lineWidth = 1
    let cell = Self.zoom
    reticle.path = CGPath(rect: CGRect(x: (Self.side - cell) / 2, y: (Self.side - cell) / 2, width: cell, height: cell), transform: nil)
    grid.fillColor = nil
    grid.lineWidth = 0.5
    grid.path = Self.gridPath()
    layer.addSublayer(pixels)
    layer.addSublayer(grid)
    layer.addSublayer(reticle)
    layer.isHidden = true
  }

  /// One line per magnified pixel edge. Built once, since the loupe never changes size.
  private static func gridPath() -> CGPath {
    let path = CGMutablePath()
    var offset = zoom
    while offset < side {
      path.addLines(between: [CGPoint(x: offset, y: 0), CGPoint(x: offset, y: side)])
      path.addLines(between: [CGPoint(x: 0, y: offset), CGPoint(x: side, y: offset)])
      offset += zoom
    }
    return path
  }

  /// The x, y label under the loupe. It sits outside the round mask, so add it beside `layer`.
  var label: CALayer { coordinates.layer }

  func style(border: CGColor, reticle color: CGColor, pill: (font: NSFont, fill: CGColor, ink: CGColor), scale: CGFloat) {
    layer.borderColor = border
    reticle.strokeColor = color
    grid.strokeColor = NSColor.labelColor.withAlphaComponent(0.18).cgColor
    coordinates.style(font: pill.font, fill: pill.fill, ink: pill.ink, scale: scale)
  }

  func show(at cursor: Point, frozen: CGImage?, scale: Double, in area: CGRect) {
    guard let frozen else { return hide() }
    let pointsAcross = Self.side / Self.zoom
    let pixelsAcross = (pointsAcross * scale).rounded()
    let maxX = CGFloat(frozen.width) - pixelsAcross, maxY = CGFloat(frozen.height) - pixelsAcross
    let crop = CGRect(
      x: min(max((cursor.x * scale - pixelsAcross / 2).rounded(), 0), maxX),
      y: min(max((cursor.y * scale - pixelsAcross / 2).rounded(), 0), maxY),
      width: pixelsAcross, height: pixelsAcross)
    pixels.contents = frozen.cropping(to: crop)

    let right = cursor.x + Self.offset + Self.side <= area.maxX
    let below = cursor.y + Self.offset + Self.side + Self.labelRoom <= area.maxY
    layer.frame.origin = CGPoint(
      x: right ? cursor.x + Self.offset : cursor.x - Self.offset - Self.side,
      y: below ? cursor.y + Self.offset : cursor.y - Self.offset - Self.side - Self.labelRoom)
    layer.isHidden = false

    let size = coordinates.set(OverlayScene.coordinates(cursor))
    coordinates.place(at: CGPoint(x: layer.frame.midX - size.width / 2, y: layer.frame.maxY + 4), inside: area)
  }

  func hide() {
    layer.isHidden = true
    coordinates.isHidden = true
  }
}
