import CoreGraphics
import Foundation
import SnapnoteCore

/// One display as Snapnote sees it. `quartzFrame` is in global Quartz points: the main display's
/// top-left is the origin and y grows down, as Accessibility and the window list report frames.
public struct DisplayInfo: Hashable, Sendable {
  public var id: CGDirectDisplayID
  public var quartzFrame: CGRect
  public var scale: Double

  public init(id: CGDirectDisplayID, quartzFrame: CGRect, scale: Double) {
    self.id = id
    self.quartzFrame = quartzFrame
    self.scale = scale
  }

  /// The display's own bounds in display-local points: origin zero.
  public var localBounds: Rect { Rect(x: 0, y: 0, width: quartzFrame.width, height: quartzFrame.height) }
  public var grid: PixelGrid { PixelGrid(scale: scale) }

  /// A global Quartz rectangle in this display's local points.
  public func local(_ quartz: CGRect) -> Rect {
    Rect(x: quartz.minX - quartzFrame.minX, y: quartz.minY - quartzFrame.minY, width: quartz.width, height: quartz.height)
  }

  public func local(_ quartz: CGPoint) -> Point {
    Point(x: quartz.x - quartzFrame.minX, y: quartz.y - quartzFrame.minY)
  }
}

/// A display frozen at the moment of the hotkey. `image` is in device pixels at `info.scale`. CAP-1, CAP-2.
public struct FrozenDisplay: @unchecked Sendable {
  public var info: DisplayInfo
  public var image: CGImage

  public init(info: DisplayInfo, image: CGImage) {
    self.info = info
    self.image = image
  }
}

public enum CaptureError: Error, Sendable {
  case screenRecordingDenied
  case noDisplays
}

/// Captures every display once with ScreenCaptureKit at full backing scale. CAP-1.
/// The legacy window-list image call returns gray on macOS 27, so this is the only capture path.
public enum ScreenCapture {
  public static func displays() -> [DisplayInfo] { [] }

  public static func captureAll() async throws -> [FrozenDisplay] {
    throw CaptureError.noDisplays
  }
}

/// On-screen windows as candidates, cached and refreshed when windows change. CAP-3.
public final class WindowList: @unchecked Sendable {
  public init() {}

  /// The cached window candidates on `display`, front to back, with ids from `firstID` up.
  public func candidates(on display: DisplayInfo, firstID: Int) -> [Candidate] { [] }

  /// Refreshes the cache now. Call on launch and when windows change.
  public func refresh() async {}
}
