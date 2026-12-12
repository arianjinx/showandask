import AppKit
import SnapnoteCore

/// The tool strip docked above the selection: six tools, the color swatch, undo and redo. ANN-2.
final class AnnotateToolbar: NSVisualEffectView {
  private static let padding = 6.0
  private static let cornerRadius = 10.0
  private static let buttonSize = 28.0

  private struct ToolItem {
    let tool: Tool
    let symbol: String
    let name: String
  }

  private static let items: [ToolItem] = [
    ToolItem(tool: .arrow, symbol: "arrow.up.right", name: "Arrow"),
    ToolItem(tool: .box, symbol: "rectangle", name: "Box"),
    ToolItem(tool: .highlight, symbol: "highlighter", name: "Highlight"),
    ToolItem(tool: .marker, symbol: "1.circle", name: "Numbered marker"),
    ToolItem(tool: .text, symbol: "textformat", name: "Text"),
    ToolItem(tool: .redact, symbol: "rectangle.checkered", name: "Redact"),
  ]

  var onPickTool: ((Tool) -> Void)?
  var onCycleColor: (() -> Void)?
  var onUndo: (() -> Void)?
  var onRedo: (() -> Void)?

  private var toolButtons: [Tool: NSButton] = [:]
  private let swatch = NSButton()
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

    let tools = Self.items.map(makeToolButton)
    configure(swatch, symbol: "circle.fill", tip: "Next color (C)", action: #selector(cycleColor))
    configure(undoButton, symbol: "arrow.uturn.backward", tip: "Undo (⌘Z)", action: #selector(undo))
    configure(redoButton, symbol: "arrow.uturn.forward", tip: "Redo (⇧⌘Z)", action: #selector(redo))

    let stack = NSStackView(views: tools + [separator(), swatch, separator(), undoButton, redoButton])
    stack.orientation = .horizontal
    stack.spacing = 2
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
    for (each, button) in toolButtons { button.state = each == tool ? .on : .off }
    swatch.image = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: "Color")?
      .withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [AnnotatePalette.color(color)]))
    swatch.setAccessibilityValue(color.rawValue)
    undoButton.isEnabled = canUndo
    redoButton.isEnabled = canRedo
  }

  private func makeToolButton(_ item: ToolItem) -> NSButton {
    let button = NSButton()
    configure(button, symbol: item.symbol, tip: "\(item.name) (\(item.tool.rawValue.uppercased()))", action: #selector(pickTool))
    button.setButtonType(.pushOnPushOff)
    button.tag = Self.items.firstIndex { $0.tool == item.tool } ?? 0
    toolButtons[item.tool] = button
    return button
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

  @objc private func pickTool(_ sender: NSButton) { onPickTool?(Self.items[sender.tag].tool) }
  @objc private func cycleColor() { onCycleColor?() }
  @objc private func undo() { onUndo?() }
  @objc private func redo() { onRedo?() }
}
