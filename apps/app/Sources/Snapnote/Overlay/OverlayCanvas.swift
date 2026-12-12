import AppKit
import QuartzCore
import SnapnoteCore

/// The layers of one capture view: the dim with its hole, the hover outline with its label and
/// breadcrumb, the selection with handles, guides and size, and the loupe. Draws an `OverlayScene`
/// inside one transaction with no animation, so hover keeps up at 120 Hz. CAP-4, SEL-1, SEL-3, SEL-4.
final class OverlayCanvas: NSView {
  private enum Metric {
    static let dimAlpha = 0.35
    static let outlineWidth: CGFloat = 2
    static let selectionWidth: CGFloat = 1
    static let guideWidth: CGFloat = 1
    static let handleRadius: CGFloat = 5
    static let labelGap: CGFloat = 6
    static let maxGuideLabels = 4
  }

  private let dim = CAShapeLayer()
  private let outline = CAShapeLayer()
  private let selection = CAShapeLayer()
  private let guideLines = CAShapeLayer()
  private let handles = CAShapeLayer()
  private let label = Pill()
  private let breadcrumb = Pill()
  private let sizeLabel = Pill()
  private let equalPadding = Pill()
  private let guideLabels = (0..<Metric.maxGuideLabels).map { _ in Pill() }
  private let loupe = Loupe()

  var frozen: CGImage?
  var scale = 2.0

  override init(frame: NSRect) {
    super.init(frame: frame)
    wantsLayer = true
    dim.fillRule = .evenOdd
    for shape in [outline, selection, guideLines] { shape.fillColor = nil }
    outline.lineWidth = Metric.outlineWidth
    selection.lineWidth = Metric.selectionWidth
    guideLines.lineWidth = Metric.guideWidth
    handles.lineWidth = 1.5
    let layers: [CALayer] = [dim, outline, selection, guideLines, handles]
      + [label, breadcrumb, sizeLabel, equalPadding].map(\.layer) + guideLabels.map(\.layer) + [loupe.layer, loupe.label]
    layers.forEach(layer!.addSublayer)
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
      let fill = NSColor.windowBackgroundColor.withAlphaComponent(0.92).cgColor
      let ink = NSColor.labelColor.cgColor
      let font = NSFont.systemFont(ofSize: 12, weight: .medium)
      let digits = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
      dim.fillColor = NSColor.black.withAlphaComponent(Metric.dimAlpha).cgColor
      outline.strokeColor = accent
      selection.strokeColor = accent
      handles.fillColor = NSColor.white.cgColor
      handles.strokeColor = accent
      guideLines.strokeColor = pink
      label.style(font: font, fill: fill, ink: ink, scale: backing)
      breadcrumb.style(font: NSFont.systemFont(ofSize: 11), fill: fill, ink: NSColor.secondaryLabelColor.cgColor, scale: backing)
      sizeLabel.style(font: digits, fill: fill, ink: ink, scale: backing)
      equalPadding.style(font: font, fill: pink, ink: NSColor.white.cgColor, scale: backing)
      guideLabels.forEach { $0.style(font: digits, fill: pink, ink: NSColor.white.cgColor, scale: backing) }
      loupe.style(border: NSColor.white.cgColor, reticle: pink, pill: (digits, fill, ink), scale: backing)
    }
  }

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

    outline.path = scene.outline.map { CGPath(rect: $0.overlayFrame, transform: nil) }
    selection.path = scene.selection.map { CGPath(rect: $0.overlayFrame, transform: nil) }
    handles.path = scene.handles ? scene.selection.map(handlePath) : nil
    drawHoverLabels(scene, in: area)
    drawGuides(scene, in: area)
    drawSize(scene, in: area)

    if let point = scene.loupe {
      loupe.show(at: point, frozen: frozen, scale: scale, in: area)
    } else {
      loupe.hide()
    }
  }

  private func drawHoverLabels(_ scene: OverlayScene, in area: CGRect) {
    guard let frame = scene.outline?.overlayFrame else {
      label.isHidden = true
      breadcrumb.isHidden = true
      return
    }
    if let text = scene.label {
      let size = label.set(text)
      let above = frame.minY - Metric.labelGap - size.height
      label.place(at: CGPoint(x: frame.minX, y: above >= area.minY ? above : frame.minY + Metric.labelGap), inside: area)
    } else {
      label.isHidden = true
    }
    if let text = scene.breadcrumb {
      let size = breadcrumb.set(text)
      let below = frame.maxY + Metric.labelGap
      breadcrumb.place(at: CGPoint(x: frame.minX, y: below + size.height <= area.maxY ? below : frame.maxY - Metric.labelGap - size.height), inside: area)
    } else {
      breadcrumb.isHidden = true
    }
  }

  private func drawGuides(_ scene: OverlayScene, in area: CGRect) {
    let lines = CGMutablePath()
    for guide in scene.guides {
      if guide.edge.isVertical {
        lines.addLines(between: [CGPoint(x: guide.position, y: area.minY), CGPoint(x: guide.position, y: area.maxY)])
      } else {
        lines.addLines(between: [CGPoint(x: area.minX, y: guide.position), CGPoint(x: area.maxX, y: guide.position)])
      }
    }
    guideLines.path = scene.guides.isEmpty ? nil : lines

    let selection = scene.selection?.overlayFrame ?? .zero
    for (index, pill) in guideLabels.enumerated() {
      guard index < scene.guides.count else {
        pill.isHidden = true
        continue
      }
      let guide = scene.guides[index]
      let size = pill.set("\(guide.distancePixels) px")
      pill.place(at: guideLabelOrigin(guide, size: size, selection: selection), inside: area)
    }

    if scene.equalPadding {
      let size = equalPadding.set("Equal padding")
      equalPadding.place(at: CGPoint(x: selection.midX - size.width / 2, y: selection.minY + Metric.labelGap), inside: area)
    } else {
      equalPadding.isHidden = true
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

  private func drawSize(_ scene: OverlayScene, in area: CGRect) {
    guard let text = scene.sizeLabel, let frame = scene.selection?.overlayFrame else {
      sizeLabel.isHidden = true
      return
    }
    let size = sizeLabel.set(text)
    let below = frame.maxY + Metric.labelGap
    let y = below + size.height <= area.maxY ? below : frame.maxY - Metric.labelGap - size.height
    sizeLabel.place(at: CGPoint(x: frame.maxX - size.width, y: y), inside: area)
  }

  private func handlePath(_ rect: Rect) -> CGPath {
    let path = CGMutablePath()
    let r = Metric.handleRadius
    for corner in Corner.allCases {
      let point = corner.point(in: rect)
      path.addEllipse(in: CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r))
    }
    return path
  }
}

private extension Rect {
  var overlayFrame: CGRect { CGRect(x: minX, y: minY, width: width, height: height) }
}
