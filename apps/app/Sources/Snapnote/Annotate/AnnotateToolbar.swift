import AppKit
import SnapnoteCore

/// The tool strip docked above the selection: six tools with their key letters, the four color
/// swatches, undo and redo. ANN-2.
final class AnnotateToolbar: NSVisualEffectView {
  private static let padding = 6.0
  private static let cornerRadius = 10.0
  private static let buttonSize = 28.0
  private static let toolHeight = 38.0

  private static func look(of tool: Tool) -> (symbol: String, name: String) {
    switch tool {
    case .arrow: ("arrow.up.right", "Arrow")
    case .box: ("rectangle", "Box")
    case .highlight: ("highlighter", "Highlight")
    case .marker: ("1.circle", "Numbered marker")
    case .text: ("t.square", "Text")
    case .redact: ("rectangle.checkered", "Redact")
    }
  }

  var onPickTool: ((Tool) -> Void)?
  var onPickColor: ((MarkColor) -> Void)?
  var onUndo: (() -> Void)?
  var onRedo: (() -> Void)?

  private var toolButtons: [Tool: NSButton] = [:]
  private var swatches: [MarkColor: SwatchButton] = [:]
  private let undoButton = NSButton()
  private let redoButton = NSButton()

  init() {
    super.init(frame: .zero)
    material = .menu
    blendingMode = .withinWindow
    state = .active
    wantsLayer = true
    layer?.cornerRadius = Self.cornerRadius
    layer?.masksToBounds = true

    let tools = Tool.allCases.map(makeToolButton)
    let colors = MarkColor.allCases.map(makeSwatch)
    let cycleKey = NSTextField(labelWithString: "C")
    cycleKey.font = .systemFont(ofSize: 9, weight: .medium)
    cycleKey.textColor = .tertiaryLabelColor
    cycleKey.toolTip = "Next color (C)"
    configure(undoButton, symbol: "arrow.uturn.backward", tip: "Undo (⌘Z)", action: #selector(undo))
    configure(redoButton, symbol: "arrow.uturn.forward", tip: "Redo (⇧⌘Z)", action: #selector(redo))

    let stack = NSStackView(views: tools + [separator()] + colors + [cycleKey, separator(), undoButton, redoButton])
    stack.orientation = .horizontal
    stack.spacing = 2
    stack.alignment = .centerY
    stack.edgeInsets = NSEdgeInsets(top: Self.padding, left: Self.padding, bottom: Self.padding, right: Self.padding)
    stack.translatesAutoresizingMaskIntoConstraints = false
    addSubview(stack)
    NSLayoutConstraint.activate([
      stack.leadingAnchor.constraint(equalTo: leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: trailingAnchor),
      stack.topAnchor.constraint(equalTo: topAnchor),
      stack.bottomAnchor.constraint(equalTo: bottomAnchor),
    ])
    setFrameSize(fittingSize)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("AnnotateToolbar is built in code") }

  func show(tool: Tool, color: MarkColor, canUndo: Bool, canRedo: Bool) {
    for (each, button) in toolButtons { (button as? ToolButton)?.isActive = each == tool }
    for (each, swatch) in swatches { swatch.isCurrent = each == color }
    undoButton.isEnabled = canUndo
    redoButton.isEnabled = canRedo
  }

  private func makeToolButton(_ tool: Tool) -> NSButton {
    let look = Self.look(of: tool)
    let button = ToolButton(symbol: look.symbol, key: String(tool.key), name: look.name)
    button.toolTip = "\(look.name) (\(tool.key))"
    button.target = self
    button.action = #selector(pickTool)
    button.tag = Tool.allCases.firstIndex(of: tool) ?? 0
    button.translatesAutoresizingMaskIntoConstraints = false
    button.widthAnchor.constraint(equalToConstant: Self.buttonSize + 4).isActive = true
    button.heightAnchor.constraint(equalToConstant: Self.toolHeight).isActive = true
    toolButtons[tool] = button
    return button
  }

  private func makeSwatch(_ color: MarkColor) -> NSButton {
    let swatch = SwatchButton(color: AnnotatePalette.color(color), name: color.rawValue)
    swatch.toolTip = "\(color.rawValue.capitalized) (C cycles)"
    swatch.target = self
    swatch.action = #selector(pickColor)
    swatch.tag = MarkColor.allCases.firstIndex(of: color) ?? 0
    swatch.translatesAutoresizingMaskIntoConstraints = false
    swatch.widthAnchor.constraint(equalToConstant: 20).isActive = true
    swatch.heightAnchor.constraint(equalToConstant: 20).isActive = true
    swatches[color] = swatch
    return swatch
  }

  private func configure(_ button: NSButton, symbol: String, tip: String, action: Selector) {
    button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: tip)
    button.imagePosition = .imageOnly
    button.bezelStyle = .accessoryBar
    button.isBordered = true
    button.showsBorderOnlyWhileMouseInside = true
    button.toolTip = tip
    button.target = self
    button.action = action
    button.translatesAutoresizingMaskIntoConstraints = false
    button.widthAnchor.constraint(equalToConstant: Self.buttonSize).isActive = true
    button.heightAnchor.constraint(equalToConstant: Self.buttonSize).isActive = true
  }

  private func separator() -> NSView {
    let line = NSBox()
    line.boxType = .separator
    line.translatesAutoresizingMaskIntoConstraints = false
    line.heightAnchor.constraint(equalToConstant: Self.buttonSize - 8).isActive = true
    return line
  }

  @objc private func pickTool(_ sender: NSButton) { onPickTool?(Tool.allCases[sender.tag]) }
  @objc private func pickColor(_ sender: NSButton) { onPickColor?(MarkColor.allCases[sender.tag]) }
  @objc private func undo() { onUndo?() }
  @objc private func redo() { onRedo?() }
}

/// A tool: its glyph with its key letter under it. The active tool is a filled accent square.
final class ToolButton: NSButton {
  private let glyph = NSImageView()
  private let letter = NSTextField(labelWithString: "")

  var isActive = false {
    didSet {
      layer?.backgroundColor = isActive ? NSColor.controlAccentColor.cgColor : nil
      glyph.contentTintColor = isActive ? .white : .labelColor
      letter.textColor = isActive ? NSColor.white.withAlphaComponent(0.85) : .tertiaryLabelColor
      setAccessibilityValue(isActive ? "selected" : nil)
    }
  }

  init(symbol: String, key: String, name: String) {
    super.init(frame: .zero)
    title = ""
    isBordered = false
    setButtonType(.momentaryPushIn)
    wantsLayer = true
    layer?.cornerRadius = 6
    layer?.cornerCurve = .continuous
    glyph.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
      .withSymbolConfiguration(.init(pointSize: 15, weight: .regular))
    glyph.contentTintColor = .labelColor
    letter.stringValue = key
    letter.font = .systemFont(ofSize: 8, weight: .medium)
    letter.textColor = .tertiaryLabelColor
    letter.alignment = .center
    for view in [glyph, letter] {
      view.translatesAutoresizingMaskIntoConstraints = false
      addSubview(view)
    }
    NSLayoutConstraint.activate([
      glyph.centerXAnchor.constraint(equalTo: centerXAnchor),
      glyph.topAnchor.constraint(equalTo: topAnchor, constant: 5),
      letter.centerXAnchor.constraint(equalTo: centerXAnchor),
      letter.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -3),
    ])
    setAccessibilityLabel(name)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("ToolButton is built in code") }

  /// The glyph and letter are display only, so every click lands on the button.
  override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }

  
}

/// One of the four colors, a dot that gets a ring while it is the current color.
final class SwatchButton: NSButton {
  private let color: NSColor

  var isCurrent = false {
    didSet {
      needsDisplay = true
      setAccessibilityValue(isCurrent ? "current" : nil)
    }
  }

  init(color: NSColor, name: String) {
    self.color = color
    super.init(frame: .zero)
    title = ""
    isBordered = false
    setAccessibilityLabel(name)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("SwatchButton is built in code") }

  override func draw(_ dirtyRect: NSRect) {
    let dot = bounds.insetBy(dx: 5, dy: 5)
    color.setFill()
    NSBezierPath(ovalIn: dot).fill()
    guard isCurrent else { return }
    NSColor.labelColor.setStroke()
    let ring = NSBezierPath(ovalIn: bounds.insetBy(dx: 1.5, dy: 1.5))
    ring.lineWidth = 1.5
    ring.stroke()
  }
}
