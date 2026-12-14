import AppKit
import ShowAndAskCore

/// The prompt's text view. Each key goes to `onKey` first, so ⏎, esc and Tab act even while typing.
/// While an input method is composing, keys go to the text view, so ⏎ commits the composition. PRM-2, PRM-3.
final class PromptTextView: NSTextView {
  var onKey: ((KeyPress) -> Bool)?
  var onFocus: (() -> Void)?

  private static let editingCommands: [Character: Selector] = [
    "a": #selector(selectAll(_:)), "c": #selector(copy(_:)), "v": #selector(paste(_:)), "x": #selector(cut(_:)),
  ]

  override func keyDown(with event: NSEvent) {
    if hasMarkedText() { return super.keyDown(with: event) }
    if let press = KeyPress(event: event), onKey?(press) == true { return }
    super.keyDown(with: event)
  }

  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    guard window?.firstResponder === self, let press = KeyPress(event: event) else { return super.performKeyEquivalent(with: event) }
    if onKey?(press) == true { return true }
    if press.modifiers == .command, case .character(let key) = press.key, let command = Self.editingCommands[key] {
      return tryToPerform(command, with: nil)
    }
    return super.performKeyEquivalent(with: event)
  }

  override func becomeFirstResponder() -> Bool {
    let became = super.becomeFirstResponder()
    if became { onFocus?() }
    return became
  }
}

final class PlaceholderLabel: NSTextField {
  override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// A button that hands its mouse-down to a drag session instead of clicking.
final class DragOutButton: PanelButton {
  var onPress: ((NSEvent) -> Void)?

  init() { super.init(style: .chip) }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("DragOutButton is built in code") }

  override func mouseDown(with event: NSEvent) { onPress?(event) }
}

/// The dark panel docked under the selection: "Prompt for your AI", the prompt, and Drag out,
/// Cancel and Copy, each with its key. PRM-1, PRM-4.
final class PromptPanel: NSVisualEffectView, NSTextViewDelegate {
  static let maxVisibleLines = 8
  private static let padding = 12.0
  private static let spacing = 8.0
  private static let cornerRadius = 12.0
  private static let textInset = NSSize(width: 4, height: 6)
  private static let buttonHeight = 28.0

  let textView = PromptTextView()
  var onCopy: (() -> Void)?
  var onCancel: (() -> Void)?
  var onDragOut: ((NSEvent) -> Void)?
  var onTextChange: ((String) -> Void)?
  var onHeightChange: (() -> Void)?

  private let title = NSTextField(labelWithString: "")
  private let focusHint = NSTextField(labelWithString: "")
  /// Plain English hint, in secondary color while the prompt is empty.
  private let placeholder = PlaceholderLabel(labelWithString: "Ask your AI… ⏎ copies")
  private let scroll = NSScrollView()
  private let dragOut = DragOutButton()
  private let cancel = PanelButton(style: .plain)
  private let copyButton = PanelButton(style: .filled)

  init() {
    super.init(frame: .zero)
    appearance = NSAppearance(named: .darkAqua)
    material = .hudWindow
    blendingMode = .withinWindow
    state = .active
    wantsLayer = true
    layer?.cornerRadius = Self.cornerRadius
    layer?.masksToBounds = true

    configureTitle()
    configureText()
    placeholder.font = textView.font
    placeholder.textColor = .secondaryLabelColor
    configureButtons()
    [title, focusHint, scroll, placeholder, dragOut, cancel, copyButton].forEach(addSubview)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("PromptPanel is built in code") }

  override var isFlipped: Bool { true }

  var text: String {
    get { textView.string }
    set {
      guard newValue != textView.string else { return }
      textView.string = newValue
      syncPlaceholder()
      onHeightChange?()
    }
  }

  /// Puts the caret at a UTF-16 offset into the prompt.
  func placeCursor(at offset: Int) {
    let location = min(max(0, offset), (textView.string as NSString).length)
    textView.setSelectedRange(NSRange(location: location, length: 0))
    textView.scrollRangeToVisible(textView.selectedRange())
  }

  func insertNewLine() {
    textView.insertNewlineIgnoringFieldEditor(nil)
  }

  /// The panel height for the current text: it grows with each line up to eight, then scrolls. PRM-4.
  func preferredHeight(width: Double) -> Double {
    Self.padding + title.intrinsicContentSize.height + Self.spacing + textHeight(width: width)
      + Self.spacing + Self.buttonHeight + Self.padding
  }

  override func layout() {
    super.layout()
    let width = bounds.width - 2 * Self.padding
    let titleHeight = title.intrinsicContentSize.height
    let hintSize = NSSize(width: ceil(focusHint.attributedStringValue.size().width) + 4, height: titleHeight + 6)
    focusHint.frame = NSRect(
      x: bounds.width - Self.padding - hintSize.width, y: Self.padding - 3, width: hintSize.width, height: titleHeight + 6)
    title.frame = NSRect(x: Self.padding, y: Self.padding, width: max(0, width - hintSize.width - Self.spacing), height: titleHeight)
    let textTop = title.frame.maxY + Self.spacing
    scroll.frame = NSRect(x: Self.padding, y: textTop, width: width, height: textHeight(width: bounds.width))
    let placeholderSize = placeholder.intrinsicContentSize
    let padding = textView.textContainer?.lineFragmentPadding ?? 0
    placeholder.frame = NSRect(
      x: scroll.frame.minX + Self.textInset.width + padding, y: scroll.frame.minY + Self.textInset.height,
      width: min(placeholderSize.width, width), height: placeholderSize.height)
    let buttonsTop = scroll.frame.maxY + Self.spacing
    layoutButtons(top: buttonsTop)
  }

  var showsPlaceholder: Bool { !placeholder.isHidden }

  private func syncPlaceholder() { placeholder.isHidden = !textView.string.isEmpty }

  func textDidChange(_ notification: Notification) {
    syncPlaceholder()
    onTextChange?(textView.string)
    onHeightChange?()
  }

  private func layoutButtons(top: Double) {
    let size = { (button: NSButton) in NSSize(width: button.intrinsicContentSize.width, height: Self.buttonHeight) }
    dragOut.frame = NSRect(origin: NSPoint(x: Self.padding, y: top), size: size(dragOut))
    cancel.frame = NSRect(origin: NSPoint(x: dragOut.frame.maxX + Self.spacing, y: top), size: size(cancel))
    let copySize = size(copyButton)
    copyButton.frame = NSRect(origin: NSPoint(x: bounds.width - Self.padding - copySize.width, y: top), size: copySize)
  }

  private func textHeight(width: Double) -> Double {
    guard let font = textView.font else { return 0 }
    let lineHeight = ceil(font.ascender - font.descender + font.leading)
    let textWidth = max(1, width - 2 * Self.padding)
    if textView.frame.width != textWidth { textView.setFrameSize(NSSize(width: textWidth, height: textView.frame.height)) }
    let used = max(lineHeight, laidOutTextHeight())
    return min(used, lineHeight * Double(Self.maxVisibleLines)) + 2 * Self.textInset.height
  }

  /// The height of the laid-out text, on whichever text system the view runs. A view made with
  /// `NSTextView()` runs TextKit 1, where `textLayoutManager` is nil.
  private func laidOutTextHeight() -> Double {
    if let layout = textView.textLayoutManager {
      layout.ensureLayout(for: layout.documentRange)
      return layout.usageBoundsForTextContainer.height
    }
    guard let layout = textView.layoutManager, let container = textView.textContainer else { return 0 }
    layout.ensureLayout(for: container)
    return layout.usedRect(for: container).height
  }

  private func configureText() {
    textView.font = .systemFont(ofSize: NSFont.systemFontSize)
    textView.textColor = .labelColor
    textView.drawsBackground = false
    textView.isRichText = false
    textView.allowsUndo = false
    textView.isAutomaticQuoteSubstitutionEnabled = false
    textView.isAutomaticDashSubstitutionEnabled = false
    textView.textContainerInset = Self.textInset
    textView.isVerticallyResizable = true
    textView.isHorizontallyResizable = false
    textView.autoresizingMask = [.width]
    textView.textContainer?.widthTracksTextView = true
    textView.delegate = self
    textView.setAccessibilityLabel("Prompt for your AI")
    scroll.documentView = textView
    scroll.drawsBackground = false
    scroll.hasVerticalScroller = true
    scroll.autohidesScrollers = true
    scroll.borderType = .noBorder
    scroll.wantsLayer = true
    scroll.layer?.cornerRadius = 6
    scroll.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.08).cgColor
  }

  /// "PROMPT FOR YOUR AI" in small tracked capitals, and the Tab key that moves focus here.
  private func configureTitle() {
    let font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize - 1, weight: .semibold)
    title.attributedStringValue = NSAttributedString(
      string: "PROMPT FOR YOUR AI",
      attributes: [.font: font, .foregroundColor: NSColor.secondaryLabelColor, .kern: 0.6])
    let hint = NSMutableAttributedString(
      string: "focus ", attributes: [.font: font, .foregroundColor: NSColor.secondaryLabelColor])
    hint.append(Keycap.attributed("Tab", font: font))
    focusHint.attributedStringValue = hint
  }

  private func configureButtons() {
    let font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize + 1)
    dragOut.setLabel(leading: [Keycap.symbol("circle.grid.3x3.fill", font: font, ink: .secondaryLabelColor)], title: "Drag out")
    dragOut.toolTip = "Drag the shot into another app"
    dragOut.onPress = { [weak self] event in self?.onDragOut?(event) }
    cancel.setLabel(leading: [Keycap.attributed("esc", font: font)], title: "Cancel")
    cancel.toolTip = "Cancel (esc)"
    cancel.target = self
    cancel.action = #selector(cancelPressed)
    copyButton.setLabel(
      leading: [Keycap.symbol("doc.on.doc", font: font, ink: .white)], title: "Copy",
      trailing: [Keycap.attributed("⏎", font: font, ink: .white)])
    copyButton.toolTip = "Copy image and prompt (⏎)"
    copyButton.target = self
    copyButton.action = #selector(copyPressed)
  }

  /// ⌃ was held with the capture key: ⏎ and the main button save a PNG instead of copying. OUT-4.
  func savesInstead() {
    let font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize + 1)
    copyButton.setLabel(
      leading: [Keycap.symbol("square.and.arrow.down", font: font, ink: .white)], title: "Save",
      trailing: [Keycap.attributed("⏎", font: font, ink: .white)])
    copyButton.toolTip = "Save to Pictures › ShowAndAsk (⏎)"
    placeholder.stringValue = "Ask your AI… ⏎ saves"
    needsLayout = true
  }

  @objc private func copyPressed() { onCopy?() }
  @objc private func cancelPressed() { onCancel?() }
}
