import AppKit
import SnapnoteCore
import SnapnoteMac

/// The floating thumbnail bottom-left of the active display for 6 s after a copy. OUT-3.
final class ThumbnailPanel {
  static let shared = ThumbnailPanel()

  /// Called when the person clicks the thumbnail or presses E over it.
  var onReopen: ((Shot, FrozenDisplay) -> Void)?

  func show(_ exported: ExportedShot, frozen: FrozenDisplay) {}
}
