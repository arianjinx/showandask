import Foundation

/// Moving the whole selection in annotate. Marks stay on their screen pixels, so only the selection moves.
public enum SelectionMove {
  /// `start` shifted by `pointer - press`, on `grid`, kept whole inside `display`.
  /// With `lockAxis`, only the larger of the two offsets applies. SEL-2, ANN-6.
  public static func moved(_ start: Rect, press: Point, pointer: Point, lockAxis: Bool,
                           in display: Rect, grid: PixelGrid) -> Rect {
    var dx = pointer.x - press.x, dy = pointer.y - press.y
    if lockAxis {
      if abs(dx) >= abs(dy) { dy = 0 } else { dx = 0 }
    }
    let x = (start.minX + grid.round(dx)).clamped(display.minX, max(display.minX, display.maxX - start.width))
    let y = (start.minY + grid.round(dy)).clamped(display.minY, max(display.minY, display.maxY - start.height))
    return Rect(x: x, y: y, width: start.width, height: start.height)
  }
}
