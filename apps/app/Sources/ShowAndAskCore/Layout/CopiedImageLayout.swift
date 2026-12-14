/// Where a copied image sits on the overlay of one display, for marking it up without a capture.
public enum CopiedImageLayout {
  /// The space kept clear on every side, so the toolbar and prompt panel can dock around the image.
  public static let margin = 48.0

  /// The image's rectangle in display-local points: one image pixel per display pixel, scaled down
  /// only to fit inside `bounds` less `margin`, centered, with every edge on the pixel grid.
  public static func place(pixelWidth: Int, pixelHeight: Int, in bounds: Rect, grid: PixelGrid) -> Rect {
    let natural = Size(width: Double(pixelWidth) / grid.scale, height: Double(pixelHeight) / grid.scale)
    let room = Size(width: max(1, bounds.width - 2 * margin), height: max(1, bounds.height - 2 * margin))
    let fit = min(1, room.width / natural.width, room.height / natural.height)
    let size = Size(width: natural.width * fit, height: natural.height * fit)
    let origin = Point(x: bounds.minX + (bounds.width - size.width) / 2, y: bounds.minY + (bounds.height - size.height) / 2)
    return grid.round(Rect(origin: origin, size: size))
  }
}
