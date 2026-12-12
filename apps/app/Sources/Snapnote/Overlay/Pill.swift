import AppKit
import QuartzCore

/// A small rounded label: one line of text on a filled capsule.
final class Pill {
  private static let inset = CGSize(width: 7, height: 3)

  let layer = CALayer()
  private let text = CATextLayer()
  private var font = NSFont.systemFont(ofSize: 12, weight: .medium)

  init() {
    layer.cornerRadius = 5
    layer.cornerCurve = .continuous
    text.alignmentMode = .center
    text.truncationMode = .end
    layer.addSublayer(text)
    layer.isHidden = true
  }

  var isHidden: Bool {
    get { layer.isHidden }
    set { layer.isHidden = newValue }
  }

  func style(font: NSFont, fill: CGColor, ink: CGColor, scale: CGFloat) {
    self.font = font
    layer.backgroundColor = fill
    text.foregroundColor = ink
    text.font = font
    text.fontSize = font.pointSize
    text.contentsScale = scale
    layer.contentsScale = scale
  }

  /// Sets the text and sizes the pill to fit it. Returns the pill's size.
  @discardableResult
  func set(_ string: String) -> CGSize {
    let measured = (string as NSString).size(withAttributes: [.font: font])
    let size = CGSize(width: ceil(measured.width) + 2 * Self.inset.width, height: ceil(measured.height) + 2 * Self.inset.height)
    text.string = string
    layer.bounds.size = size
    text.frame = CGRect(x: Self.inset.width, y: Self.inset.height, width: ceil(measured.width), height: ceil(measured.height))
    return size
  }

  /// Shows the pill with its top-left corner at `origin`, moved inside `area`.
  func place(at origin: CGPoint, inside area: CGRect) {
    let x = min(max(origin.x, area.minX), area.maxX - layer.bounds.width)
    let y = min(max(origin.y, area.minY), area.maxY - layer.bounds.height)
    layer.frame.origin = CGPoint(x: x, y: y)
    layer.isHidden = false
  }
}
