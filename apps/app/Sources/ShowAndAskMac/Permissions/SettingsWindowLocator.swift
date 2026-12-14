import AppKit
import CoreGraphics
import ShowAndAskCore

/// Finds the System Settings window. Window bounds and owner PIDs need no permission; window names
/// do, so nothing here reads one. This is the window list, not a capture.
public enum SettingsWindowLocator {
  public static let bundleID = "com.apple.systempreferences"

  /// The largest on-screen Settings window, in global top-left coordinates, or nil when none shows.
  public static func frame() -> Rect? {
    let pids = Set(NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).map(\.processIdentifier))
    guard !pids.isEmpty,
      let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
    else { return nil }
    let frames = list.compactMap { info -> Rect? in
      guard let pid = info[kCGWindowOwnerPID as String] as? pid_t, pids.contains(pid),
        info[kCGWindowLayer as String] as? Int == 0,
        (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
        let bounds = info[kCGWindowBounds as String] as? NSDictionary,
        let cg = CGRect(dictionaryRepresentation: bounds)
      else { return nil }
      let rect = Rect(x: cg.minX, y: cg.minY, width: cg.width, height: cg.height)
      return PermissionHelperAnchor.isMainWindow(rect) ? rect : nil
    }
    return frames.max { $0.area < $1.area }
  }

  /// Whether Settings is the app in front.
  public static var isFrontmost: Bool {
    NSWorkspace.shared.frontmostApplication?.bundleIdentifier == bundleID
  }
}
