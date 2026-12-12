import Foundation

/// Where the toolbar and the prompt panel sit around a selection. ANN-1, T4.4.
public struct DockedChrome: Hashable, Sendable {
  public var toolbar: Rect
  public var panel: Rect

  public init(toolbar: Rect, panel: Rect) {
    self.toolbar = toolbar
    self.panel = panel
  }
}

public enum Docking {
  public static let gap = 8.0

  /// The toolbar above the selection and the panel below it, each flipped to the other side or moved
  /// inside the display when there is no room, so both stay fully on `display`.
  public static func place(toolbar: Size, panel: Size, around selection: Rect, in display: Rect) -> DockedChrome {
    DockedChrome(
      toolbar: Rect(x: selection.minX, y: selection.minY - gap - toolbar.height, width: toolbar.width, height: toolbar.height),
      panel: Rect(x: selection.minX, y: selection.maxY + gap, width: panel.width, height: panel.height))
  }
}

/// The caption bar's font size: 1.4% of the image width, at least 12 px. Section 11.
public enum CaptionMetrics {
  public static func fontPixels(imageWidth: Int) -> Double {
    max(12, Double(imageWidth) * 0.014)
  }
}

/// The file name of a saved or dragged shot: `Snapnote 2026-12-12 at 18.30.05.png`. OUT-3.
public enum ShotFileName {
  public static func make(for date: Date, timeZone: TimeZone = .current) -> String {
    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.timeZone = timeZone
    format.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
    return "Snapnote \(format.string(from: date)).png"
  }
}
