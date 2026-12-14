import AppKit

/// A flat button for the prompt panel: plain text, a faint chip, or the filled accent default.
/// It draws its own fill so it looks the same whether or not the window is key.
class PanelButton: NSButton {
  enum Style { case plain, chip, filled }

  private let style: Style
  private static let height = 28.0

  init(style: Style) {
    self.style = style
    super.init(frame: .zero)
    isBordered = false
    setButtonType(.momentaryPushIn)
    wantsLayer = true
    layer?.cornerRadius = 6
    layer?.cornerCurve = .continuous
    refusesFirstResponder = true
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("PanelButton is built in code") }

  /// Sets the label from parts: leading attachments, then the title, then trailing attachments.
  func setLabel(leading: [NSAttributedString] = [], title: String, trailing: [NSAttributedString] = []) {
    let font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize + 1, weight: style == .filled ? .semibold : .regular)
    let ink: NSColor = style == .filled ? .white : (style == .plain ? .secondaryLabelColor : .labelColor)
    let line = NSMutableAttributedString()
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: ink]
    for part in leading {
      line.append(part)
      line.append(NSAttributedString(string: " ", attributes: attributes))
    }
    line.append(NSAttributedString(string: title, attributes: attributes))
    for part in trailing {
      line.append(NSAttributedString(string: " ", attributes: attributes))
      line.append(part)
    }
    attributedTitle = line
    setAccessibilityLabel(title)
    invalidateIntrinsicContentSize()
  }

  override var intrinsicContentSize: NSSize {
    let text = attributedTitle.size()
    return NSSize(width: ceil(text.width) + (style == .plain ? 8 : 20), height: Self.height)
  }

  override func updateLayer() {
    switch style {
    case .plain: layer?.backgroundColor = nil
    case .chip: layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.1).cgColor
    case .filled: layer?.backgroundColor = NSColor.controlAccentColor.cgColor
    }
  }

  override var wantsUpdateLayer: Bool { true }

  override var isHighlighted: Bool {
    didSet { alphaValue = isHighlighted ? 0.7 : 1 }
  }
}
