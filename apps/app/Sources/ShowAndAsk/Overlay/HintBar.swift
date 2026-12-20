import AppKit
import ShowAndAskCore
import ShowAndAskMac

/// The bar near the bottom of the overlay that lists the keys of the current phase, with a one-line
/// offer of element snapping while Accessibility is off and not yet asked for. CAP-8.
final class HintBar: NSVisualEffectView {
  private static let padding = NSEdgeInsets(top: 8, left: 14, bottom: 8, right: 14)

  private let keys = NSTextField(labelWithString: "")
  private let notice = NSTextField(labelWithAttributedString: HintBar.offer())
  private let stack: NSStackView
  private var hint: OverlayScene.Hint?

  init() {
    stack = NSStackView(views: [keys, notice])
    super.init(frame: .zero)
    material = .hudWindow
    blendingMode = .withinWindow
    state = .active
    wantsLayer = true
    layer?.cornerRadius = 10
    layer?.cornerCurve = .continuous
    stack.orientation = .vertical
    stack.alignment = .centerX
    stack.spacing = 4
    stack.translatesAutoresizingMaskIntoConstraints = false
    addSubview(stack)
    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.padding.left),
      stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.padding.right),
      stack.topAnchor.constraint(equalTo: topAnchor, constant: Self.padding.top),
      stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Self.padding.bottom),
    ])
    isHidden = true
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("HintBar is built in code") }

  override var isFlipped: Bool { true }

  var showsAccessibilityNotice: Bool {
    get { !notice.isHidden }
    set { notice.isHidden = !newValue }
  }

  /// Shows the keys of `hint`, or hides the bar. Returns true when the bar's size may have changed.
  func show(_ hint: OverlayScene.Hint?) -> Bool {
    guard hint != self.hint else { return false }
    self.hint = hint
    isHidden = hint == nil
    guard let hint else { return true }
    keys.attributedStringValue = Self.line(hint.items)
    return true
  }

  /// "A  Also snap to buttons and panels · asks for System & App Protection Override" on macOS 27.3,
  /// quieter than the keys above it.
  private static func offer() -> NSAttributedString {
    let font = NSFont.systemFont(ofSize: 11)
    let line = NSMutableAttributedString(attributedString: Keycap.attributed("A", font: font))
    line.append(NSAttributedString(
      string: " Also snap to buttons and panels · asks for \(Permission.accessibility.name)",
      attributes: [.font: font, .foregroundColor: NSColor.secondaryLabelColor]))
    return line
  }

  private static func line(_ items: [HintItem]) -> NSAttributedString {
    let font = NSFont.systemFont(ofSize: 12)
    let action: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.labelColor]
    let line = NSMutableAttributedString()
    for (index, item) in items.enumerated() {
      if index > 0 { line.append(NSAttributedString(string: "     ", attributes: action)) }
      line.append(Keycap.attributed(item.key, font: font))
      line.append(NSAttributedString(string: " " + item.action, attributes: action))
    }
    return line
  }
}
