import AppKit
import QuartzCore
import ShowAndAskCore
import ShowAndAskMac

/// What the canvas draws besides the marks: which mark is picked and which is being retyped.
struct CanvasChrome: Hashable {
  var selectedID: Int?
  var editingTextID: Int?
}

/// The layers of the annotate canvas, in display-local points inside a flipped view: the frozen
/// display, the dim outside the selection, the marks clipped to the selection, and the handles.
/// ANN-1, ANN-4 (on-screen preview only), ANN-6.
final class CanvasLayers {
  private static let dimAlpha = 0.45
  private static let handleSize = 8.0
  private static let arrowHeadLength = 16.0
  private static let arrowHeadWidth = 14.0
  private static let redactBlock = 10.0
  private static let markerTextHeight = 16.0

  let root = CALayer()
  private let image = CALayer()
  private let dim = CAShapeLayer()
  private let marks = CALayer()
  private let marksMask = CAShapeLayer()
  private let chrome = CALayer()
  private let frozen: FrozenDisplay

  init(frozen: FrozenDisplay, bounds: CGRect) {
    self.frozen = frozen
    for layer in [root, image, marks, chrome] {
      layer.frame = bounds
      layer.contentsScale = frozen.info.scale
    }
    image.contents = frozen.image
    image.contentsGravity = .resize
    dim.frame = bounds
    dim.fillRule = .evenOdd
    dim.fillColor = NSColor.black.withAlphaComponent(Self.dimAlpha).cgColor
    marks.mask = marksMask
    [image, dim, marks, chrome].forEach(root.addSublayer)
  }

  func update(_ shot: Shot, chrome state: CanvasChrome) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    let selection = shot.selection.cg
    let outside = CGMutablePath()
    outside.addRect(root.bounds)
    outside.addRect(selection)
    dim.path = outside
    marksMask.path = CGPath(rect: selection, transform: nil)
    marks.sublayers = shot.annotations.filter { $0.id != state.editingTextID }.flatMap(layers(for:))
    chrome.sublayers = selectionChrome(selection) + annotationChrome(shot, selectedID: state.selectedID)
    CATransaction.commit()
  }

  private func layers(for annotation: Annotation) -> [CALayer] {
    let color = AnnotatePalette.color(annotation.color).cgColor
    switch annotation.shape {
    case .arrow(let from, let to): return arrow(from: from.cg, to: to.cg, color: color)
    case .box(let rect):
      let box = shape(CGPath(rect: rect.cg, transform: nil))
      box.strokeColor = color
      box.fillColor = nil
      box.lineWidth = AnnotatePalette.strokeWidth
      return [box]
    case .highlight(let rect):
      let fill = shape(CGPath(rect: rect.cg, transform: nil))
      fill.fillColor = AnnotatePalette.color(annotation.color).withAlphaComponent(AnnotatePalette.highlightAlpha).cgColor
      return [fill]
    case .redact(let rect): return [pixelated(rect.cg)]
    case .marker(let center, let number): return marker(center: center, number: number, color: annotation.color)
    case .text(let origin, let string): return text(string, origin: origin, color: color)
    }
  }

  private func shape(_ path: CGPath) -> CAShapeLayer {
    let layer = CAShapeLayer()
    layer.frame = root.bounds
    layer.contentsScale = frozen.info.scale
    layer.path = path
    return layer
  }

  private func arrow(from: CGPoint, to: CGPoint, color: CGColor) -> [CALayer] {
    let length = hypot(to.x - from.x, to.y - from.y)
    guard length > 0 else { return [] }
    let ux = (to.x - from.x) / length, uy = (to.y - from.y) / length
    let headLength = min(Self.arrowHeadLength, length)
    let base = CGPoint(x: to.x - ux * headLength, y: to.y - uy * headLength)
    let half = Self.arrowHeadWidth / 2
    let shaftPath = CGMutablePath()
    shaftPath.move(to: from)
    shaftPath.addLine(to: base)
    let shaft = shape(shaftPath)
    shaft.strokeColor = color
    shaft.lineWidth = AnnotatePalette.strokeWidth
    shaft.lineCap = .round
    let headPath = CGMutablePath()
    headPath.addLines(between: [
      to, CGPoint(x: base.x - uy * half, y: base.y + ux * half), CGPoint(x: base.x + uy * half, y: base.y - ux * half),
    ])
    headPath.closeSubpath()
    let head = shape(headPath)
    head.fillColor = color
    return [shaft, head]
  }

  private func marker(center: Point, number: Int, color: MarkColor) -> [CALayer] {
    let frame = AnnotationGeometry.bounds(of: .marker(center: center, number: number), textSize: AnnotatePalette.textSize).cg
    let disc = shape(CGPath(roundedRect: frame, cornerWidth: frame.height / 2, cornerHeight: frame.height / 2, transform: nil))
    disc.fillColor = AnnotatePalette.color(color).cgColor
    disc.strokeColor = NSColor.white.cgColor
    disc.lineWidth = 1.5
    let label = CATextLayer()
    label.string = String(number)
    label.font = AnnotatePalette.markerFont
    label.fontSize = AnnotatePalette.markerFont.pointSize
    label.foregroundColor = AnnotatePalette.onColor(color).cgColor
    label.alignmentMode = .center
    label.contentsScale = frozen.info.scale
    label.frame = CGRect(x: frame.minX, y: frame.midY - Self.markerTextHeight / 2, width: frame.width, height: Self.markerTextHeight)
    return [disc, label]
  }

  /// The string over a dark rounded backing, the same as the export draws it.
  private func text(_ string: String, origin: Point, color: CGColor) -> [CALayer] {
    let layer = CATextLayer()
    layer.string = string
    layer.font = AnnotatePalette.textFont
    layer.fontSize = AnnotatePalette.textFont.pointSize
    layer.foregroundColor = color
    layer.contentsScale = frozen.info.scale
    let frame = Rect(origin: origin, size: AnnotatePalette.textSize(string)).cg
    layer.frame = frame
    let backing = CALayer()
    backing.backgroundColor = CGColor(gray: 0, alpha: MarkStyle.textBackingAlpha)
    backing.cornerRadius = MarkStyle.textBackingRadius
    backing.frame = frame.insetBy(dx: -MarkStyle.textBackingPadding, dy: -MarkStyle.textBackingPadding)
    return [backing, layer]
  }

  private func pixelated(_ rect: CGRect) -> CALayer {
    let layer = CALayer()
    layer.frame = rect
    layer.backgroundColor = NSColor.gray.cgColor
    layer.contents = pixelatedImage(of: rect)
    return layer
  }

  private func pixelatedImage(of rect: CGRect) -> CGImage? {
    let scale = frozen.info.scale
    let pixels = CGRect(x: rect.minX * scale, y: rect.minY * scale, width: rect.width * scale, height: rect.height * scale).integral
    guard let source = frozen.image.cropping(to: pixels) else { return nil }
    let blocks = CGSize(width: max(1, Int(rect.width / Self.redactBlock)), height: max(1, Int(rect.height / Self.redactBlock)))
    guard let small = redraw(source, size: blocks, quality: .medium) else { return nil }
    return redraw(small, size: CGSize(width: source.width, height: source.height), quality: .none)
  }

  private func redraw(_ image: CGImage, size: CGSize, quality: CGInterpolationQuality) -> CGImage? {
    guard let context = CGContext(
      data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    context.interpolationQuality = quality
    context.draw(image, in: CGRect(origin: .zero, size: size))
    return context.makeImage()
  }

  private func selectionChrome(_ selection: CGRect) -> [CALayer] {
    let border = shape(CGPath(rect: selection, transform: nil))
    border.fillColor = nil
    border.strokeColor = NSColor.white.withAlphaComponent(0.9).cgColor
    border.lineWidth = 1
    let points = SelectionHandle.all.map { $0.position(on: Rect(cg: selection)).cg }
    return [border, handles(at: points, fill: .white)]
  }

  private func annotationChrome(_ shot: Shot, selectedID: Int?) -> [CALayer] {
    guard let picked = shot.annotations.first(where: { $0.id == selectedID }) else { return [] }
    let bounds = AnnotationGeometry.bounds(of: picked.shape, textSize: AnnotatePalette.textSize).outset(by: 3).cg
    let outline = shape(CGPath(rect: bounds, transform: nil))
    outline.fillColor = nil
    outline.strokeColor = NSColor.controlAccentColor.cgColor
    outline.lineWidth = 1
    outline.lineDashPattern = [4, 3]
    let points = AnnotationGeometry.handles(of: picked.shape).map { $0.1.cg }
    return [outline, handles(at: points, fill: .controlAccentColor)]
  }

  private func handles(at points: [CGPoint], fill: NSColor) -> CALayer {
    let path = CGMutablePath()
    let half = Self.handleSize / 2
    for point in points {
      path.addEllipse(in: CGRect(x: point.x - half, y: point.y - half, width: Self.handleSize, height: Self.handleSize))
    }
    let layer = shape(path)
    layer.fillColor = fill.cgColor
    layer.strokeColor = NSColor.black.withAlphaComponent(0.35).cgColor
    layer.lineWidth = 1
    return layer
  }
}

extension Rect {
  var cg: CGRect { CGRect(x: minX, y: minY, width: width, height: height) }
  init(cg rect: CGRect) { self.init(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height) }
}

extension Point {
  var cg: CGPoint { CGPoint(x: x, y: y) }
  init(cg point: CGPoint) { self.init(x: point.x, y: point.y) }
}
