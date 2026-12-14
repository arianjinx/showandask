import AppKit
import ShowAndAskCore

/// The card the thumbnail lives in: the picture with its drag hint, a "Copied" line, the Edit button
/// and the countdown. It owns hover, so moving from the picture to a button does not resume the timer. OUT-3.
final class ThumbnailCard: NSVisualEffectView {
  private static let cornerRadius: CGFloat = 12

  let picture = ThumbnailView(frame: .zero)
  var onInput: ((ThumbnailInput) -> Void)? {
    didSet { picture.onInput = onInput }
  }

  private let dragChip = ChipLabel()
  private let copied = NSTextField(labelWithString: "")
  private let edit = PanelButton(style: .chip)
  private let countdown = NSTextField(labelWithString: "")
  private var arrangement = ThumbnailPlacement.layout(forImage: .zero)

  init() {
    super.init(frame: .zero)
    material = .hudWindow
    blendingMode = .behindWindow
    state = .active
    wantsLayer = true
    layer?.cornerRadius = Self.cornerRadius
    layer?.cornerCurve = .continuous
    layer?.masksToBounds = true
    let font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
    dragChip.setContent(
      leading: Keycap.symbol("circle.grid.3x3.fill", font: font, ink: .white), title: "Drag into any chat", font: font)
    copied.font = .systemFont(ofSize: NSFont.systemFontSize - 1, weight: .semibold)
    countdown.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
    countdown.textColor = .secondaryLabelColor
    countdown.alignment = .right
    edit.setLabel(
      leading: [Keycap.symbol("pencil", font: font)], title: "Edit", trailing: [Keycap.attributed("E", font: font)])
    edit.toolTip = "Edit (E)"
    edit.target = self
    edit.action = #selector(editPressed)
    [picture, dragChip, copied, edit, countdown].forEach(addSubview)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("ThumbnailCard is built in code") }

  override var isFlipped: Bool { true }

  /// Sizes the card for a picture of `image` points and returns its size.
  func arrange(forImage image: CGSize) -> CGSize {
    arrangement = ThumbnailPlacement.layout(forImage: image)
    setFrameSize(arrangement.card)
    needsLayout = true
    return arrangement.card
  }

  func show(promptCopied: Bool, delivery: ShotDelivery, saveFailed: Bool) {
    let font = copied.font ?? .systemFont(ofSize: 12)
    let mark = saveFailed
      ? Keycap.symbol("exclamationmark.triangle.fill", font: font, palette: [.black, .systemYellow])
      : Keycap.symbol("checkmark.circle.fill", font: font, palette: [.white, .systemGreen])
    let text = NSMutableAttributedString(attributedString: mark)
    let words = CopiedNotice.text(promptCopied: promptCopied, delivery: delivery, saveFailed: saveFailed)
    text.append(NSAttributedString(string: "  " + words, attributes: [.font: font, .foregroundColor: NSColor.labelColor]))
    copied.attributedStringValue = text
  }

  func showCountdown(left: TimeInterval, paused: Bool) {
    countdown.stringValue = CopiedNotice.countdown(left: left, paused: paused)
  }

  override func layout() {
    super.layout()
    picture.frame = arrangement.picture
    let chip = dragChip.intrinsicContentSize
    dragChip.frame = CGRect(x: arrangement.picture.minX + 6, y: arrangement.picture.minY + 6, width: chip.width, height: chip.height)
    copied.frame = arrangement.copied
    let editWidth = edit.intrinsicContentSize.width
    edit.frame = CGRect(x: arrangement.row.minX, y: arrangement.row.minY, width: editWidth, height: arrangement.row.height)
    let left = edit.frame.maxX + 8
    countdown.frame = CGRect(
      x: left, y: arrangement.row.minY + (arrangement.row.height - 16) / 2, width: arrangement.row.maxX - left, height: 16)
  }

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    trackingAreas.forEach(removeTrackingArea)
    addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
  }

  override func mouseEntered(with event: NSEvent) { onInput?(.hoverBegan) }
  override func mouseExited(with event: NSEvent) { onInput?(.hoverEnded) }

  @objc private func editPressed() { onInput?(.click) }
}

/// A small dark label with an optional leading symbol, laid over the picture.
private final class ChipLabel: NSView {
  private let label = NSTextField(labelWithString: "")
  private static let inset = NSSize(width: 8, height: 3)

  override init(frame: NSRect) {
    super.init(frame: frame)
    wantsLayer = true
    layer?.cornerRadius = 8
    layer?.cornerCurve = .continuous
    layer?.backgroundColor = NSColor.black.withAlphaComponent(0.6).cgColor
    addSubview(label)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("ChipLabel is built in code") }

  override var isFlipped: Bool { true }
  override func hitTest(_ point: NSPoint) -> NSView? { nil }

  func setContent(leading: NSAttributedString, title: String, font: NSFont) {
    let line = NSMutableAttributedString(attributedString: leading)
    line.append(NSAttributedString(string: " " + title, attributes: [.font: font, .foregroundColor: NSColor.white]))
    label.attributedStringValue = line
    invalidateIntrinsicContentSize()
  }

  override var intrinsicContentSize: NSSize {
    let text = label.attributedStringValue.size()
    return NSSize(width: ceil(text.width) + 6 + 2 * Self.inset.width, height: ceil(text.height) + 2 * Self.inset.height)
  }

  override func layout() {
    super.layout()
    let text = label.attributedStringValue.size()
    label.frame = NSRect(x: Self.inset.width, y: Self.inset.height, width: ceil(text.width) + 6, height: ceil(text.height))
  }
}
