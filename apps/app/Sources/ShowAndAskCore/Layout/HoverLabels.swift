import Foundation

/// Where the hover label and the breadcrumb sit around the hovered crop. CAP-4.
public struct HoverLabelPlacement: Hashable, Sendable {
  public var label: Point?
  public var breadcrumb: Point?

  public init(label: Point?, breadcrumb: Point?) {
    self.label = label
    self.breadcrumb = breadcrumb
  }
}

public enum HoverLabels {
  public static let gap = 6.0

  /// The label above the crop's top left and the breadcrumb below it. Neither ever enters the band of
  /// `reserved` points at the top of `display`, which holds the menu bar and the notch, nor leaves the display:
  /// the label moves inside the crop, or below it when the crop is too short or sits in the band itself.
  public static func place(label: Size?, breadcrumb: Size?, around crop: Rect, in display: Rect, reserved: Double) -> HoverLabelPlacement {
    let top = min(display.minY + max(reserved, 0), display.maxY)
    let free = Rect(x: display.minX, y: top, width: display.width, height: display.maxY - top)
    let x = { (width: Double) in clamp(crop.minX, free.minX, free.maxX - width) }
    let labelPoint = label.map { Point(x: x($0.width), y: labelY($0.height, crop, free)) }
    var below = crop.maxY + gap
    if let label, let labelPoint, labelPoint.y >= crop.maxY { below = labelPoint.y + label.height + gap }
    let breadcrumbPoint = breadcrumb.map { size in
      let y = below + size.height <= free.maxY ? below : min(crop.maxY, free.maxY) - gap - size.height
      return Point(x: x(size.width), y: clamp(y, free.minY, free.maxY - size.height))
    }
    return HoverLabelPlacement(label: labelPoint, breadcrumb: breadcrumbPoint)
  }

  private static func labelY(_ height: Double, _ crop: Rect, _ free: Rect) -> Double {
    let above = crop.minY - gap - height
    if above >= free.minY { return above }
    let inside = max(crop.minY, free.minY) + gap
    if inside + height <= min(crop.maxY, free.maxY) { return inside }
    let below = max(crop.maxY, free.minY) + gap
    if below + height <= free.maxY { return below }
    return clamp(inside, free.minY, free.maxY - height)
  }

  private static func clamp(_ value: Double, _ low: Double, _ high: Double) -> Double {
    max(low, min(value, high))
  }
}
