import AppKit
import ShowAndAskCore
import ShowAndAskMac

/// The Screen Recording ask, shown the first time capture needs it and each time after while it is
/// off: what it unlocks, the promise, and what works without it, over the live screen instead of a
/// black capture. Esc, Not Now or a click outside the card closes it. Section 11.
final class PermissionNotice: NSView {
  private let onOpenSettings: () -> Void
  private let onMarkUp: () -> Void
  private let onCancel: () -> Void
  private let card = NSVisualEffectView()

  init(
    canMarkUpCopiedImage: Bool, onOpenSettings: @escaping () -> Void, onMarkUp: @escaping () -> Void,
    onCancel: @escaping () -> Void
  ) {
    self.onOpenSettings = onOpenSettings
    self.onMarkUp = onMarkUp
    self.onCancel = onCancel
    super.init(frame: .zero)
    wantsLayer = true
    layer?.backgroundColor = NSColor.black.withAlphaComponent(0.35).cgColor
    buildCard(canMarkUpCopiedImage: canMarkUpCopiedImage)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("PermissionNotice is built in code") }

  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func keyDown(with event: NSEvent) {
    if UInt32(event.keyCode) == KeyCode.escape { onCancel() } else { super.keyDown(with: event) }
  }

  override func mouseDown(with event: NSEvent) {
    if !card.frame.contains(convert(event.locationInWindow, from: nil)) { onCancel() }
  }

  private func buildCard(canMarkUpCopiedImage: Bool) {
    let permission = Permission.screenRecording
    let icon = NSImageView(image: NSImage(systemSymbolName: permission.symbol, accessibilityDescription: nil) ?? NSImage())
    icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 32, weight: .regular)
    icon.contentTintColor = .controlAccentColor
    let title = NSTextField(labelWithString: "Allow Screen Recording to capture")
    title.font = .systemFont(ofSize: 15, weight: .semibold)
    let body = Self.paragraph(permission.unlocks + " " + permission.safety, color: .labelColor)
    let without = Self.paragraph(
      canMarkUpCopiedImage ? "Without it, you can still mark up the image you copied." : permission.without,
      color: .secondaryLabelColor)
    let open = NSButton(title: "Open System Settings", target: self, action: #selector(openSettings))
    open.keyEquivalent = "\r"
    open.bezelColor = .controlAccentColor
    let cancel = NSButton(title: "Not Now", target: self, action: #selector(cancel))
    cancel.keyEquivalent = "\u{1b}"
    var row: [NSView] = [cancel]
    if canMarkUpCopiedImage { row.append(NSButton(title: "Mark Up Copied Image", target: self, action: #selector(markUp))) }
    row.append(open)
    let buttons = NSStackView(views: row)
    let stack = NSStackView(views: [icon, title, body, without, buttons])
    stack.orientation = .vertical
    stack.spacing = 10
    stack.setCustomSpacing(12, after: title)
    stack.setCustomSpacing(18, after: without)
    stack.edgeInsets = NSEdgeInsets(top: 24, left: 24, bottom: 20, right: 24)
    stack.translatesAutoresizingMaskIntoConstraints = false

    card.material = .popover
    card.state = .active
    card.wantsLayer = true
    card.layer?.cornerRadius = 14
    card.layer?.cornerCurve = .continuous
    card.translatesAutoresizingMaskIntoConstraints = false
    card.addSubview(stack)
    addSubview(card)
    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: card.leadingAnchor), stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
      stack.topAnchor.constraint(equalTo: card.topAnchor), stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
      card.centerXAnchor.constraint(equalTo: centerXAnchor), card.centerYAnchor.constraint(equalTo: centerYAnchor),
      card.widthAnchor.constraint(equalToConstant: canMarkUpCopiedImage ? 440 : 380),
    ])
  }

  private static func paragraph(_ text: String, color: NSColor) -> NSTextField {
    let field = NSTextField(wrappingLabelWithString: text)
    field.alignment = .center
    field.textColor = color
    field.preferredMaxLayoutWidth = 320
    return field
  }

  @objc private func openSettings() { onOpenSettings() }
  @objc private func markUp() { onMarkUp() }
  @objc private func cancel() { onCancel() }
}
