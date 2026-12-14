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
  /// inside the display when there is no room, so both stay fully on `display` and never overlap.
  public static func place(toolbar: Size, panel: Size, around selection: Rect, in display: Rect) -> DockedChrome {
    let column = Column(toolbar: toolbar.height, panel: panel.height, selection: selection, display: display)
    let (toolbarY, panelY) = column.firstFit ?? column.fallback
    return DockedChrome(
      toolbar: Rect(x: alignedX(toolbar.width, selection, display), y: toolbarY, width: toolbar.width, height: toolbar.height),
      panel: Rect(x: alignedX(panel.width, selection, display), y: panelY, width: panel.width, height: panel.height))
  }

  private static func alignedX(_ width: Double, _ selection: Rect, _ display: Rect) -> Double {
    clamp(selection.minX, from: display.minX, to: display.maxX - width)
  }

  static func clamp(_ value: Double, from low: Double, to high: Double) -> Double {
    max(low, min(value, high))
  }

  /// The vertical placements, tried in order of preference.
  private struct Column {
    let toolbar: Double
    let panel: Double
    let selection: Rect
    let display: Rect

    var top: Double { max(selection.minY, display.minY) }
    var bottom: Double { min(selection.maxY, display.maxY) }

    var candidates: [(toolbar: Double, panel: Double)] {
      let toolbarAbove = selection.minY - gap - toolbar
      let panelBelow = selection.maxY + gap
      let panelAbove = selection.minY - gap - panel
      let toolbarInside = top + gap
      let panelInside = bottom - gap - panel
      return [
        (toolbarAbove, panelBelow),
        (selection.maxY + gap, selection.maxY + gap + toolbar + gap),
        (panelAbove - gap - toolbar, panelAbove),
        (toolbarInside, panelBelow),
        (toolbarAbove, panelInside),
        (toolbarInside, panelAbove),
        (toolbarInside, panelInside),
      ]
    }

    var firstFit: (Double, Double)? {
      candidates.first { fits($0.toolbar, toolbar) && fits($0.panel, panel) && apart($0.toolbar, $0.panel) }
    }

    /// The last resort when nothing fits: the toolbar at the top of the display, the panel at the bottom.
    var fallback: (Double, Double) {
      let toolbarY = clamp(display.minY + gap, from: display.minY, to: display.maxY - toolbar)
      let panelY = clamp(display.maxY - gap - panel, from: toolbarY + toolbar, to: display.maxY - panel)
      return (toolbarY, panelY)
    }

    private func fits(_ y: Double, _ height: Double) -> Bool {
      y >= display.minY && y + height <= display.maxY
    }

    private func apart(_ toolbarY: Double, _ panelY: Double) -> Bool {
      toolbarY + toolbar <= panelY || panelY + panel <= toolbarY
    }
  }
}

/// The caption bar's font size: 1.4% of the image width, at least 13 points at the export scale. Section 11.
public enum CaptionMetrics {
  public static func fontPixels(imageWidth: Int, scale: Double) -> Double {
    max(13 * scale, Double(imageWidth) * 0.014)
  }
}

/// The file name of a saved or dragged shot: `ShowAndAsk 2026-12-12 at 18.30.05.png`. A second shot
/// saved in the same second is number 2: `ShowAndAsk 2026-12-12 at 18.30.05 2.png`. OUT-3, OUT-4.
public enum ShotFileName {
  public static func make(for date: Date, timeZone: TimeZone = .current, number: Int = 1) -> String {
    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.timeZone = timeZone
    format.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
    let suffix = number > 1 ? " \(number)" : ""
    return "ShowAndAsk \(format.string(from: date))\(suffix).png"
  }
}
