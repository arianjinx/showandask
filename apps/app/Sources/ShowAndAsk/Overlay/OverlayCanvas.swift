import AppKit
import QuartzCore
import ShowAndAskCore

/// The layers of one capture view: the dim with its hole, the hover outline with its label and
/// breadcrumb, the selection, guides and size, and the loupe. Draws an `OverlayScene`
/// inside one transaction with no animation, so hover keeps up at 120 Hz. CAP-4, SEL-1, SEL-3, SEL-4.
final class OverlayCanvas: NSView {
  private enum Metric {
    static let dimAlpha = 0.35
    static let outlineWidth: CGFloat = 2
    static let selectionWidth: CGFloat = 1
    static let guideWidth: CGFloat = 1
    static let labelGap: CGFloat = 6
    static let maxGuideLabels = 4
    static let guideReach: CGFloat = 40
    static let dash: [NSNumber] = [4, 3]
    static let cropTint = 0.08
    static let neighborAlpha = 0.7
  }

  private let dim = CAShapeLayer()
  private let neighborLines = CAShapeLayer()
  private let crop = CAShapeLayer()
  private let outline = CAShapeLayer()
  private let selection = CAShapeLayer()
  private let guideLines = CAShapeLayer()
  private let label = Pill()
  private let breadcrumb = Pill()
  private let sizeLabel = Pill()
  private let equalPadding = Pill()
  private let guideLabels = (0..<Metric.maxGuideLabels).map { _ in Pill() }
  private let loupe = Loupe()

  private var drawnNeighbors: [Rect] = []

  var frozen: CGImage?
  var scale = 2.0
  /// The menu bar and notch band the hover labels stay out of, read once per capture, never on hover.
  var topBand = 0.0

  override init(frame: NSRect) {
    super.init(frame: frame)
    wantsLayer = true
    dim.fillRule = .evenOdd
    for shape in [neighborLines, outline, selection, guideLines] { shape.fillColor = nil }
    for shape in [neighborLines, outline] { shape.lineDashPattern = Metric.dash }
    neighborLines.lineWidth = Metric.selectionWidth
    outline.lineWidth = Metric.selectionWidth
    crop.lineWidth = Metric.outlineWidth
    selection.lineWidth = Metric.selectionWidth
    guideLines.lineWidth = Metric.guideWidth
    let layers: [CALayer] = [dim, neighborLines, crop, outline, selection, guideLines]
      + [label, breadcrumb, sizeLabel, equalPadding].map(\.layer) + guideLabels.map(\.layer) + [loupe.layer, loupe.label]
    guard let root = layer else { preconditionFailure("wantsLayer gives the canvas its backing layer") }
    layers.forEach(root.addSublayer)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("OverlayCanvas is built in code") }

  override var isFlipped: Bool { true }

  override func viewDidChangeEffectiveAppearance() {
    super.viewDidChangeEffectiveAppearance()
    applyColors()
  }

  override func viewDidChangeBackingProperties() {
    super.viewDidChangeBackingProperties()
    applyColors()
  }

  func applyColors() {
    effectiveAppearance.performAsCurrentDrawingAppearance {
      let backing = window?.backingScaleFactor ?? 2
      let accent = NSColor.controlAccentColor.cgColor
      let pink = NSColor.systemPink.cgColor
      let pinkPill = (NSColor.systemPink.blended(withFraction: 0.25, of: .black) ?? .systemPink).cgColor
      let fill = NSColor.windowBackgroundColor.withAlphaComponent(0.92).cgColor
      let ink = NSColor.labelColor.cgColor
      let font = NSFont.systemFont(ofSize: 12, weight: .medium)
      let digits = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
      dim.fillColor = NSColor.black.withAlphaComponent(Metric.dimAlpha).cgColor
      crop.strokeColor = accent
      crop.fillColor = NSColor.controlAccentColor.withAlphaComponent(Metric.cropTint).cgColor
      outline.strokeColor = accent
      neighborLines.strokeColor = NSColor.controlAccentColor.withAlphaComponent(Metric.neighborAlpha).cgColor
      selection.strokeColor = accent
      guideLines.strokeColor = pink
      label.style(font: font, fill: accent, ink: NSColor.white.cgColor, scale: backing)
      breadcrumb.style(font: NSFont.systemFont(ofSize: 11), fill: fill, ink: ink, scale: backing)
      sizeLabel.style(font: digits, fill: fill, ink: ink, scale: backing)
      equalPadding.style(font: font, fill: pinkPill, ink: NSColor.white.cgColor, scale: backing)
      guideLabels.forEach { $0.style(font: digits, fill: pinkPill, ink: NSColor.white.cgColor, scale: backing) }
      loupe.style(border: NSColor.white.cgColor, reticle: pink, pill: (digits, fill, ink), scale: backing)
    }
  }

  /// The crop is solid and tinted. The element sits dashed inside it, and drops out when ⌥ makes them equal.
  func draw(_ scene: OverlayScene) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }

    let area = bounds
    let dimPath = CGMutablePath()
    dimPath.addRect(area)
    if let hole = scene.hole { dimPath.addRect(hole.overlayFrame) }
    dim.frame = area
    dim.path = dimPath

    crop.path = scene.crop.map { CGPath(rect: $0.overlayFrame, transform: nil) }
    outline.path = scene.outline == scene.crop ? nil : scene.outline.map { CGPath(rect: $0.overlayFrame, transform: nil) }
    drawNeighbors(scene.neighbors)
    selection.path = scene.selection.map { CGPath(rect: $0.overlayFrame, transform: nil) }
    drawHoverLabels(scene, in: area)
    drawGuides(scene, in: area)
    drawSize(scene, in: area)

    if let point = scene.loupe {
      loupe.show(at: point, frozen: frozen, scale: scale, in: area)
    } else {
      loupe.hide()
    }
  }

  /// Rebuilds the dashed path only when the neighbors change, which is once per candidate, not per mouse move.
  private func drawNeighbors(_ rects: [Rect]) {
    guard rects != drawnNeighbors else { return }
    drawnNeighbors = rects
    guard !rects.isEmpty else {
      neighborLines.path = nil
      return
    }
    let path = CGMutablePath()
    for rect in rects { path.addRect(rect.overlayFrame) }
    neighborLines.path = path
  }

  /// The label and the breadcrumb stay out of the menu bar and the notch, so they never cover the menus. CAP-4.
  private func drawHoverLabels(_ scene: OverlayScene, in area: CGRect) {
    guard let crop = scene.crop else {
      label.isHidden = true
      breadcrumb.isHidden = true
      return
    }
    let labelSize = scene.label.map { label.set($0, chips: scene.labelChips) }
    let breadcrumbSize = scene.breadcrumb.isEmpty ? nil : breadcrumb.set(path: scene.breadcrumb, chips: ["↑", "↓"])
    let placement = HoverLabels.place(
      label: labelSize.map { Size(width: $0.width, height: $0.height) },
      breadcrumb: breadcrumbSize.map { Size(width: $0.width, height: $0.height) }, around: crop,
      in: Rect(x: area.minX, y: area.minY, width: area.width, height: area.height), reserved: topBand)
    for (pill, origin) in [(label, placement.label), (breadcrumb, placement.breadcrumb)] {
      guard let origin else {
        pill.isHidden = true
        continue
      }
      pill.place(at: CGPoint(x: origin.x, y: origin.y), inside: area)
    }
  }

  /// The points at the top of `screen` that the menu bar or the notch cover, also while the menu bar hides.
  static func topBand(of screen: NSScreen?) -> Double {
    guard let screen else { return 0 }
    return max(screen.frame.maxY - screen.visibleFrame.maxY, screen.safeAreaInsets.top)
  }

  private func drawGuides(_ scene: OverlayScene, in area: CGRect) {
    let selection = scene.selection?.overlayFrame ?? .zero
    let reach = Metric.guideReach
    let lines = CGMutablePath()
    for guide in scene.guides {
      if guide.edge.isVertical {
        lines.addLines(between: [CGPoint(x: guide.position, y: selection.minY - reach), CGPoint(x: guide.position, y: selection.maxY + reach)])
      } else {
        lines.addLines(between: [CGPoint(x: selection.minX - reach, y: guide.position), CGPoint(x: selection.maxX + reach, y: guide.position)])
      }
    }
    guideLines.path = scene.guides.isEmpty ? nil : lines

    for (index, pill) in guideLabels.enumerated() {
      guard index < scene.guides.count else {
        pill.isHidden = true
        continue
      }
      let guide = scene.guides[index]
      let size = pill.set("\(guide.distancePixels)")
      pill.place(at: guideLabelOrigin(guide, size: size, selection: selection), inside: area)
    }
  }

  private func guideLabelOrigin(_ guide: SnapGuide, size: CGSize, selection: CGRect) -> CGPoint {
    let gap = Metric.labelGap
    switch guide.edge {
    case .left: return CGPoint(x: guide.position - size.width - gap, y: selection.midY - size.height / 2)
    case .right: return CGPoint(x: guide.position + gap, y: selection.midY - size.height / 2)
    case .top: return CGPoint(x: selection.midX - size.width / 2, y: guide.position - size.height - gap)
    case .bottom: return CGPoint(x: selection.midX - size.width / 2, y: guide.position + gap)
    }
  }

  /// The size pill sits bottom right under the selection, and "Equal padding" centered below it.
  private func drawSize(_ scene: OverlayScene, in area: CGRect) {
    guard let text = scene.sizeLabel, let frame = scene.selection?.overlayFrame else {
      sizeLabel.isHidden = true
      equalPadding.isHidden = true
      return
    }
    let size = sizeLabel.set(text)
    let below = frame.maxY + Metric.labelGap
    let fits = below + size.height <= area.maxY
    sizeLabel.place(at: CGPoint(x: frame.maxX - size.width, y: fits ? below : frame.maxY - Metric.labelGap - size.height), inside: area)
    guard scene.equalPadding else {
      equalPadding.isHidden = true
      return
    }
    let padding = equalPadding.set(OverlayScene.equalPaddingLabel(pixels: scene.equalPaddingPixels))
    let lower = fits ? below + size.height + Metric.labelGap : frame.maxY - 2 * Metric.labelGap - size.height - padding.height
    equalPadding.place(at: CGPoint(x: frame.midX - padding.width / 2, y: lower), inside: area)
  }
}

private extension Rect {
  var overlayFrame: CGRect { CGRect(x: minX, y: minY, width: width, height: height) }
}
