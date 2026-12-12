import Foundation
import SnapnoteCore

/// Global hotkeys through Carbon RegisterEventHotKey, which needs no permission. T1.3.
@MainActor
public final class HotkeyCenter {
  private let handler: (ShortcutAction) -> Void

  public init(handler: @escaping (ShortcutAction) -> Void) {
    self.handler = handler
  }

  /// Unregisters every key and registers `set`. Returns the actions whose key the system refused.
  @discardableResult
  public func apply(_ set: ShortcutSet) -> [ShortcutAction] { [] }
}

/// Whether macOS's own screenshot shortcuts (⌘⇧3, ⌘⇧4, ⌘⇧5) are still on. ONB-2, T6.1.
public enum SystemScreenshotKeys {
  public static func anyEnabled() -> Bool { true }

  /// Opens System Settings at Keyboard › Keyboard Shortcuts.
  public static func openSettings() {}
}
