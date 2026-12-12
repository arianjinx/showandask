import AppKit
import QuartzCore

/// A small rounded label: one line of text on a filled capsule, with optional keycap chips after it.
final class Pill {
  private static let inset = CGSize(width: 7, height: 3)
  private static let chipGap: CGFloat = 6
  private static let chipInset: CGFloat = 4
  private static let maxChips = 2

  let layer = CALayer()
  private let text = CATextLayer()
  private let chips = (0..<maxChips).map { _ in (box: CALayer(), text: CATextLayer()) }
  private var font = NSFont.systemFont(ofSize: 12, weight: .medium)
  private var ink = NSColor.labelColor
  /// The last content, drawn again when the colors change so attributed text never keeps a stale ink.
  private var redraw: (() -> Void)?

  init() {
    layer.cornerRadius = 5
    layer.cornerCurve = .continuous
    text.alignmentMode = .center
    text.truncationMode = .end
    layer.addSublayer(text)
    for chip in chips {
      chip.box.cornerRadius = 3
      chip.box.addSublayer(chip.text)
      chip.text.alignmentMode = .center
      chip.box.isHidden = true
      layer.addSublayer(chip.box)
    }
    layer.isHidden = true
  }

  var isHidden: Bool {
    get { layer.isHidden }
    set { layer.isHidden = newValue }
  }

  func style(font: NSFont, fill: CGColor, ink: CGColor, scale: CGFloat) {
    self.font = font
    self.ink = NSColor(cgColor: ink) ?? .labelColor
    layer.backgroundColor = fill
    layer.contentsScale = scale
    for layer in [text] + chips.map(\.text) {
      layer.foregroundColor = ink
      layer.font = font
      layer.fontSize = layer === text ? font.pointSize : font.pointSize - 2
      layer.contentsScale = scale
    }
    for chip in chips { chip.box.backgroundColor = self.ink.withAlphaComponent(0.22).cgColor }
    redraw?()
  }

  /// Shows `string`, followed by one chip per key.
  @discardableResult
  func set(_ string: String, chips keys: [String] = []) -> CGSize {
    redraw = { [unowned self] in set(string, chips: keys) }
    return layout(NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: ink.cgColor]), keys: keys)
  }

  /// Shows a path of names joined with ›, the last one bold, followed by one chip per key.
  @discardableResult
  func set(path: [String], chips keys: [String] = []) -> CGSize {
    redraw = { [unowned self] in set(path: path, chips: keys) }
    let plain: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: font.pointSize), .foregroundColor: ink.withAlphaComponent(0.8).cgColor]
    let bold: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: font.pointSize, weight: .semibold), .foregroundColor: ink.cgColor]
    let line = NSMutableAttributedString()
    for (index, name) in path.enumerated() {
      if index > 0 { line.append(NSAttributedString(string: " › ", attributes: plain)) }
      line.append(NSAttributedString(string: name, attributes: index == path.count - 1 ? bold : plain))
    }
    return layout(line, keys: keys)
  }

  func place(at origin: CGPoint, inside area: CGRect) {
    let x = min(max(origin.x, area.minX), area.maxX - layer.bounds.width)
    let y = min(max(origin.y, area.minY), area.maxY - layer.bounds.height)
    layer.frame.origin = CGPoint(x: x, y: y)
    layer.isHidden = false
  }

  private func layout(_ line: NSAttributedString, keys: [String]) -> CGSize {
    let measured = line.size()
    let textSize = CGSize(width: ceil(measured.width), height: ceil(measured.height))
    let height = textSize.height + 2 * Self.inset.height
    text.string = line
    text.frame = CGRect(x: Self.inset.width, y: Self.inset.height, width: textSize.width, height: textSize.height)
    var x = Self.inset.width + textSize.width
    let chipFont = NSFont.systemFont(ofSize: font.pointSize - 2, weight: .medium)
    for (index, chip) in chips.enumerated() {
      guard index < keys.count else {
        chip.box.isHidden = true
        continue
      }
      let width = ceil((keys[index] as NSString).size(withAttributes: [.font: chipFont]).width)
      let chipHeight = ceil(chipFont.boundingRectForFont.height)
      x += Self.chipGap
      chip.box.frame = CGRect(x: x, y: (height - chipHeight) / 2, width: width + 2 * Self.chipInset, height: chipHeight)
      chip.text.string = keys[index]
      chip.text.frame = CGRect(x: 0, y: (chip.box.bounds.height - chipHeight) / 2 + 1, width: chip.box.bounds.width, height: chipHeight)
      chip.box.isHidden = false
      x += chip.box.bounds.width
    }
    let size = CGSize(width: x + Self.inset.width, height: height)
    layer.bounds.size = size
    return size
  }
}
