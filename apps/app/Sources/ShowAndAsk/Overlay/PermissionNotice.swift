import AppKit
import ShowAndAskCore

/// What the overlay shows when Screen Recording is off: the reason and a way to fix it, over the
/// live screen, instead of a black capture. Esc or a click outside the card closes it. Section 11.
final class PermissionNotice: NSView {
  private let onOpenSettings: () -> Void
  private let onCancel: () -> Void
  private let card = NSVisualEffectView()

  init(onOpenSettings: @escaping () -> Void, onCancel: @escaping () -> Void) {
    self.onOpenSettings = onOpenSettings
    self.onCancel = onCancel
    super.init(frame: .zero)
    wantsLayer = true
    layer?.backgroundColor = NSColor.black.withAlphaComponent(0.35).cgColor
    buildCard()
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

  private func buildCard() {
    let icon = NSImageView(image: NSImage(systemSymbolName: "rectangle.dashed.badge.record", accessibilityDescription: nil) ?? NSImage())
    icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 32, weight: .regular)
    icon.contentTintColor = .secondaryLabelColor
    let title = NSTextField(labelWithString: "ShowAndAsk needs Screen Recording")
    title.font = .systemFont(ofSize: 15, weight: .semibold)
    let body = NSTextField(wrappingLabelWithString:
      "Turn on ShowAndAsk in System Settings › Privacy & Security › Screen & System Audio Recording, then press the shortcut again.")
    body.alignment = .center
    body.textColor = .secondaryLabelColor
    body.preferredMaxLayoutWidth = 300
    let open = NSButton(title: "Open System Settings", target: self, action: #selector(openSettings))
    open.keyEquivalent = "\r"
    open.bezelColor = .controlAccentColor
    let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancel))
    cancel.keyEquivalent = "\u{1b}"
    let buttons = NSStackView(views: [cancel, open])
    let stack = NSStackView(views: [icon, title, body, buttons])
    stack.orientation = .vertical
    stack.spacing = 12
    stack.setCustomSpacing(18, after: body)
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
      card.widthAnchor.constraint(equalToConstant: 360),
    ])
  }

  @objc private func openSettings() { onOpenSettings() }
  @objc private func cancel() { onCancel() }
}
