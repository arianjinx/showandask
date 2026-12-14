import Foundation

/// Where the drag helper sits over the System Settings window. ONB-3.
/// All rectangles share one space: global, top-left origin, y down (what the window list reports).
public enum PermissionHelperAnchor {
  /// Width of the Settings sidebar. The helper centers on the content to its right.
  public static let sidebarWidth = 170.0
  /// Space between the helper and the bottom edge of the Settings window.
  public static let bottomInset = 14.0
  /// Space kept between the helper and the edge of the screen.
  public static let screenInset = 8.0
  /// A Settings window smaller than this is a sheet or a popup, not the main window.
  public static let minimumWindow = Size(width: 320, height: 240)

  public static func isMainWindow(_ frame: Rect) -> Bool {
    frame.width > minimumWindow.width && frame.height > minimumWindow.height
  }

  /// The helper's frame: centered under the list at the bottom of the Settings window, then moved
  /// to stay inside `visible`.
  public static func place(panel: Size, over settings: Rect, in visible: Rect) -> Rect {
    let sidebar = min(sidebarWidth, settings.width / 2)
    let contentWidth = settings.width - sidebar
    let x = settings.minX + sidebar + (contentWidth - panel.width) / 2
    let y = settings.maxY - bottomInset - panel.height
    let bounds = visible.outset(by: -screenInset)
    return Rect(
      x: x.clamped(bounds.minX, max(bounds.minX, bounds.maxX - panel.width)),
      y: y.clamped(bounds.minY, max(bounds.minY, bounds.maxY - panel.height)),
      width: panel.width, height: panel.height)
  }

  /// The screen whose visible frame overlaps `window` the most, or the first when none does.
  public static func bestScreen(for window: Rect, among screens: [Rect]) -> Rect? {
    screens.max { ($0.intersection(window)?.area ?? 0) < ($1.intersection(window)?.area ?? 0) }
  }
}
