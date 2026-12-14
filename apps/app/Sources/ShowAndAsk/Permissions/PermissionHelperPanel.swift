import AppKit

/// The floating card that sits on the System Settings window. It never takes focus, so Settings
/// stays in front and the drop target stays live. ONB-3.
final class PermissionHelperPanel: NSPanel {
  static let size = NSSize(width: 420, height: 112)

  override var canBecomeKey: Bool { false }
  override var canBecomeMain: Bool { false }

  enum Mode: Equatable {
    case turnOn
    case relaunch
  }

  private let hint = NSTextField(labelWithString: "")
  private let arrow = NSImageView(image: NSImage(systemSymbolName: "arrow.up", accessibilityDescription: nil) ?? NSImage())
  private let chip = AppDragChip()
  private let relaunch = NSButton(title: "Relaunch ShowAndAsk", target: nil, action: nil)
  private let alreadyOn = NSButton(title: "Already on? Relaunch", target: nil, action: nil)
  private let offersRelaunchLink: Bool
  private let onClose: () -> Void
  private let onRelaunch: () -> Void

  init(offersRelaunchLink: Bool, onClose: @escaping () -> Void, onRelaunch: @escaping () -> Void) {
    self.offersRelaunchLink = offersRelaunchLink
    self.onClose = onClose
    self.onRelaunch = onRelaunch
    super.init(
      contentRect: NSRect(origin: .zero, size: Self.size),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    isFloatingPanel = true
    level = .floating
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    hidesOnDeactivate = false
    isOpaque = false
    backgroundColor = .clear
    hasShadow = true
    isReleasedWhenClosed = false
    isMovableByWindowBackground = false
    contentView = buildContent(offersRelaunchLink: offersRelaunchLink)
    set(.turnOn)
  }

  func set(_ mode: Mode) {
    switch mode {
    case .turnOn:
      hint.stringValue = "Turn on ShowAndAsk above, or drag it into the list"
      arrow.isHidden = false
      chip.isHidden = false
      relaunch.isHidden = true
    case .relaunch:
      hint.stringValue = "It is on. ShowAndAsk needs a restart to use it."
      arrow.isHidden = true
      chip.isHidden = true
      relaunch.isHidden = false
    }
    alreadyOn.isHidden = !(offersRelaunchLink && mode == .turnOn)
  }

  private func buildContent(offersRelaunchLink: Bool) -> NSView {
    let card = NSVisualEffectView()
    card.material = .popover
    card.state = .active
    card.wantsLayer = true
    card.layer?.cornerRadius = 18
    card.layer?.cornerCurve = .continuous

    arrow.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 14, weight: .bold)
    arrow.contentTintColor = .controlAccentColor
    hint.font = .systemFont(ofSize: 14, weight: .semibold)
    hint.lineBreakMode = .byTruncatingTail
    let top = NSStackView(views: [arrow, hint])
    top.spacing = 8

    relaunch.target = self
    relaunch.action = #selector(relaunchPressed)
    relaunch.bezelColor = .controlAccentColor
    alreadyOn.target = self
    alreadyOn.action = #selector(relaunchPressed)
    alreadyOn.isBordered = false
    alreadyOn.font = .systemFont(ofSize: 12)
    alreadyOn.contentTintColor = .secondaryLabelColor
    let bottom = NSStackView(views: [chip, relaunch, NSView(), alreadyOn])
    bottom.spacing = 12
    bottom.alignment = .centerY

    let stack = NSStackView(views: [top, bottom])
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 12
    stack.translatesAutoresizingMaskIntoConstraints = false
    card.addSubview(stack)

    let close = NSButton(image: NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "Close") ?? NSImage(), target: self, action: #selector(closePressed))
    close.isBordered = false
    close.contentTintColor = .tertiaryLabelColor
    close.translatesAutoresizingMaskIntoConstraints = false
    card.addSubview(close)

    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
      stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
      stack.centerYAnchor.constraint(equalTo: card.centerYAnchor),
      bottom.trailingAnchor.constraint(equalTo: stack.trailingAnchor),
      close.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
      close.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8),
    ])
    return card
  }

  @objc private func closePressed() { onClose() }
  @objc private func relaunchPressed() { onRelaunch() }
}
