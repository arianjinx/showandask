import AppKit
import SnapnoteCore

/// The bar near the bottom of the overlay that lists the keys of the current phase, with a
/// one-line notice when element snapping is off for lack of Accessibility. CAP-8.
final class HintBar: NSVisualEffectView {
  private static let items: [OverlayScene.Hint: [(key: String, action: String)]] = [
    .choosing(windowMode: false): [
      ("⏎", "Take element"), ("drag", "Draw area"), ("Space", "Window mode"),
      ("↑↓", "Parent / child"), ("⌥", "Tight crop"), ("esc", "Cancel"),
    ],
    .choosing(windowMode: true): [
      ("⏎", "Take window"), ("drag", "Draw area"), ("Space", "Element mode"), ("⌥", "Tight crop"), ("esc", "Cancel"),
    ],
    .adjusting: [
      ("⏎", "Annotate"), ("←→↑↓", "Nudge edge"), ("⇧", "10 pt"), ("drag a corner", "Resize"), ("esc", "Cancel"),
    ],
  ]
  private static let accessibilityNotice = "Element snapping needs Accessibility. Windows and shapes still snap."
  private static let padding = NSEdgeInsets(top: 8, left: 14, bottom: 8, right: 14)

  private let keys = NSTextField(labelWithString: "")
  private let notice = NSTextField(labelWithString: accessibilityNotice)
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
    notice.font = .systemFont(ofSize: 11)
    notice.textColor = .secondaryLabelColor
    stack.orientation = .vertical
    stack.alignment = .centerX
    stack.spacing = 4
    stack.edgeInsets = Self.padding
    stack.translatesAutoresizingMaskIntoConstraints = false
    addSubview(stack)
    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: leadingAnchor), stack.trailingAnchor.constraint(equalTo: trailingAnchor),
      stack.topAnchor.constraint(equalTo: topAnchor), stack.bottomAnchor.constraint(equalTo: bottomAnchor),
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
    guard let hint, let items = Self.items[hint] else { return true }
    keys.attributedStringValue = Self.line(items)
    return true
  }

  private static func line(_ items: [(key: String, action: String)]) -> NSAttributedString {
    let key: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: NSColor.labelColor]
    let action: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.secondaryLabelColor]
    let line = NSMutableAttributedString()
    for (index, item) in items.enumerated() {
      if index > 0 { line.append(NSAttributedString(string: "     ", attributes: action)) }
      line.append(NSAttributedString(string: item.key + " ", attributes: key))
      line.append(NSAttributedString(string: item.action, attributes: action))
    }
    return line
  }
}
