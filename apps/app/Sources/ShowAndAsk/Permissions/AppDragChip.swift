import AppKit

/// Writes this app's bundle the way Finder does, so System Settings accepts it in its list.
private final class AppBundleWriter: NSObject, NSPasteboardWriting {
  private let url: URL
  init(url: URL) { self.url = url }

  private static let filenames = NSPasteboard.PasteboardType("NSFilenamesPboardType")
  private static let promised = NSPasteboard.PasteboardType("com.apple.pasteboard.promised-file-url")

  func writableTypes(for pasteboard: NSPasteboard) -> [NSPasteboard.PasteboardType] {
    [.fileURL, .URL, Self.promised, Self.filenames, .string]
  }

  func pasteboardPropertyList(forType type: NSPasteboard.PasteboardType) -> Any? {
    switch type {
    case .fileURL, .URL, Self.promised: url.absoluteString
    case Self.filenames: [url.path]
    case .string: url.path
    default: nil
    }
  }
}

/// The app icon and name. Dragging it into the Settings list adds ShowAndAsk.
final class AppDragChip: NSView, NSDraggingSource {
  private let icon = NSImageView()
  private let label = NSTextField(labelWithString: "ShowAndAsk")
  private let iconSize = 36.0

  init(appURL: URL = Bundle.main.bundleURL) {
    self.appURL = appURL
    super.init(frame: .zero)
    wantsLayer = true
    layer?.cornerRadius = 10
    layer?.cornerCurve = .continuous
    layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.07).cgColor
    toolTip = "Drag ShowAndAsk into the list"

    icon.image = NSWorkspace.shared.icon(forFile: appURL.path)
    icon.imageScaling = .scaleProportionallyUpOrDown
    label.font = .systemFont(ofSize: 13, weight: .semibold)
    let row = NSStackView(views: [icon, label])
    row.spacing = 8
    row.edgeInsets = NSEdgeInsets(top: 4, left: 6, bottom: 4, right: 12)
    row.translatesAutoresizingMaskIntoConstraints = false
    addSubview(row)
    NSLayoutConstraint.activate([
      row.leadingAnchor.constraint(equalTo: leadingAnchor), row.trailingAnchor.constraint(equalTo: trailingAnchor),
      row.topAnchor.constraint(equalTo: topAnchor), row.bottomAnchor.constraint(equalTo: bottomAnchor),
      icon.widthAnchor.constraint(equalToConstant: iconSize), icon.heightAnchor.constraint(equalToConstant: iconSize),
    ])
    setAccessibilityLabel("ShowAndAsk. Drag into the System Settings list.")
  }

  private let appURL: URL

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("AppDragChip is built in code") }

  /// The panel is never key, so the first click must already start the drag.
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }

  override func mouseDown(with event: NSEvent) {
    let item = NSDraggingItem(pasteboardWriter: AppBundleWriter(url: appURL))
    let size = 56.0
    let image = NSWorkspace.shared.icon(forFile: appURL.path)
    image.size = NSSize(width: size, height: size)
    let point = convert(event.locationInWindow, from: nil)
    item.setDraggingFrame(NSRect(x: point.x - size / 2, y: point.y - size / 2, width: size, height: size), contents: image)
    let session = beginDraggingSession(with: [item], event: event, source: self)
    session.animatesToStartingPositionsOnCancelOrFail = true
    alphaValue = 0.35
  }

  func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
  func ignoreModifierKeys(for session: NSDraggingSession) -> Bool { true }
  func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) { alphaValue = 1 }
}
