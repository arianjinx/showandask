import AppKit
import SnapnoteCore
import SnapnoteMac

/// How a capture starts. Section 9.
enum CaptureMode: Sendable {
  case area, window, fullScreen
}

/// Owns the overlay panels, one per display, created at launch and kept hidden. Runs one capture
/// from the hotkey to copy or cancel. CAP-1, CAP-2, section 7.
final class OverlayCoordinator {
  static let shared = OverlayCoordinator()

  /// Called after a copy, with the exported shot and the frozen display it came from.
  var onCopied: ((ExportedShot, FrozenDisplay) -> Void)?

  private(set) var isOpen = false

  /// Creates and hides the panels. Call once at launch.
  func prepare() {}

  /// Starts a capture. A second hotkey while open is ignored, except full screen. Section 11.
  func begin(_ mode: CaptureMode) {}

  /// Reopens a copied shot for editing, with its annotations and prompt as objects. OUT-3.
  func reopen(_ shot: Shot, frozen: FrozenDisplay) {}

  func cancel() {}
}
