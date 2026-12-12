import AppKit
import Foundation

/// Drags a rendered shot out of the app as a PNG file URL plus its image data, so Finder, browsers,
/// Slack and editors all take it. Used by the Drag out button. Section 10, OUT-3.
public enum ShotDrag {
  @MainActor private static var active: DragSource?

  /// Starts a drag session from `view` for the mouse-down or mouse-dragged `event`, and calls
  /// `onEnd` with the drop's operation when the drop lands, or with an empty operation when the
  /// drag is abandoned.
  @MainActor public static func begin(
    from view: NSView, event: NSEvent, fileURL: URL, image: NSImage, onEnd: @escaping @MainActor (NSDragOperation) -> Void = { _ in }
  ) {
    let source = DragSource(fileURL: fileURL) { operation in
      active = nil
      onEnd(operation)
    }
    active = source
    let item = NSDraggingItem(pasteboardWriter: source.pasteboardItem())
    let start = view.convert(event.locationInWindow, from: nil)
    let size = previewSize(for: image.size, fitting: view.bounds.size)
    item.setDraggingFrame(NSRect(x: start.x - size.width / 2, y: start.y - size.height / 2, width: size.width, height: size.height), contents: image)
    view.beginDraggingSession(with: [item], event: event, source: source)
  }

  private static func previewSize(for image: NSSize, fitting bounds: NSSize) -> NSSize {
    guard image.width > 0, image.height > 0, bounds.width > 0, bounds.height > 0 else { return bounds }
    let fit = min(1, bounds.width / image.width, bounds.height / image.height)
    return NSSize(width: image.width * fit, height: image.height * fit)
  }
}

/// The drag's source and the provider of its PNG data, read from the file only when a target asks.
private final class DragSource: NSObject, NSDraggingSource, NSPasteboardItemDataProvider {
  let fileURL: URL
  let onEnd: @MainActor (NSDragOperation) -> Void

  init(fileURL: URL, onEnd: @escaping @MainActor (NSDragOperation) -> Void) {
    self.fileURL = fileURL
    self.onEnd = onEnd
  }

  func pasteboardItem() -> NSPasteboardItem {
    let item = NSPasteboardItem()
    item.setString(fileURL.absoluteString, forType: .fileURL)
    item.setDataProvider(self, forTypes: [.png])
    return item
  }

  func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
    .copy
  }

  func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
    MainActor.assumeIsolated { onEnd(operation) }
  }

  func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
    if let data = try? Data(contentsOf: fileURL) { item.setData(data, forType: type) }
  }
}
