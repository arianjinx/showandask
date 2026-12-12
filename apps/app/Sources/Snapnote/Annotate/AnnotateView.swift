import AppKit
import SnapnoteCore
import SnapnoteMac

/// The annotate phase on one display's overlay: the frozen selection, the toolbar docked above,
/// the prompt panel below, and the canvas tools. ANN-1 to ANN-7, PRM-1 to PRM-4.
/// It fills the overlay panel's content view; its coordinates are the display's local points.
final class AnnotateView: NSView {
  let frozen: FrozenDisplay
  private(set) var shot: Shot

  var onCopy: ((Shot) -> Void)?
  var onCancel: (() -> Void)?

  init(frozen: FrozenDisplay, shot: Shot) {
    self.frozen = frozen
    self.shot = shot
    super.init(frame: NSRect(origin: .zero, size: frozen.info.quartzFrame.size))
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("AnnotateView is built in code") }

  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }
}
