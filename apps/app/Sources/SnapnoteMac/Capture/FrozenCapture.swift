import CoreGraphics
import Foundation
import ImageIO
import ScreenCaptureKit
import SnapnoteCore
import UniformTypeIdentifiers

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

  /// The size of a full capture of this display in device pixels: points × scale.
  public var pixelSize: (width: Int, height: Int) { grid.pixelSize(of: localBounds) }

  /// A global Quartz rectangle in this display's local points.
  public func local(_ quartz: CGRect) -> Rect {
    Rect(x: quartz.minX - quartzFrame.minX, y: quartz.minY - quartzFrame.minY, width: quartz.width, height: quartz.height)
  }

  public func local(_ quartz: CGPoint) -> Point {
    Point(x: quartz.x - quartzFrame.minX, y: quartz.y - quartzFrame.minY)
  }

  /// A global Quartz rectangle in local points, cut to this display, or nil when it lies elsewhere.
  public func clippedLocal(_ quartz: CGRect) -> Rect? {
    local(quartz).intersection(localBounds)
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
  /// ScreenCaptureKit did not answer within the capture's time limit.
  case timedOut
}

/// Captures every display once with ScreenCaptureKit at full backing scale. CAP-1.
/// The legacy window-list image call returns gray on macOS 27, so this is the only capture path.
public enum ScreenCapture {
  private static let maxDisplays: UInt32 = 32

  /// Every active display with its Quartz frame and backing scale.
  public static func displays() -> [DisplayInfo] {
    var ids = [CGDirectDisplayID](repeating: 0, count: Int(maxDisplays))
    var count: UInt32 = 0
    guard CGGetActiveDisplayList(maxDisplays, &ids, &count) == .success else { return [] }
    return ids.prefix(Int(count)).map { id in
      DisplayInfo(id: id, quartzFrame: CGDisplayBounds(id), scale: backingScale(of: id))
    }
  }

  /// Starts loading the shareable content so the first capture does not wait for it. Call at launch.
  public static func warmUp() {
    ShareableContentCache.shared.refreshInBackground()
  }

  /// The longest a capture waits for ScreenCaptureKit before it gives up.
  public static let timeLimit: Duration = .seconds(2)

  /// Every display, frozen in parallel at its pixel size, without the cursor or Snapnote's own windows.
  /// Throws `CaptureError.timedOut` after `timeLimit`, and drops the shareable content fetch that may
  /// have hung, so the next capture starts a fresh one.
  public static func captureAll() async throws -> [FrozenDisplay] {
    do {
      return try await withDeadline(timeLimit) { try await captureAllNow() }
    } catch CaptureError.timedOut {
      ShareableContentCache.shared.dropPending()
      throw CaptureError.timedOut
    }
  }

  private static func captureAllNow() async throws -> [FrozenDisplay] {
    guard CGPreflightScreenCaptureAccess() else { throw CaptureError.screenRecordingDenied }
    let infos = displays()
    guard !infos.isEmpty else { throw CaptureError.noDisplays }
    let targets = try await ShareableContentCache.shared.targets(covering: infos.map(\.id))
    defer { ShareableContentCache.shared.refreshInBackground() }
    let frozen = try await withThrowingTaskGroup(of: FrozenDisplay?.self) { group in
      for info in infos {
        group.addTask { try await capture(info, targets: targets) }
      }
      var frozen: [FrozenDisplay] = []
      for try await display in group {
        if let display { frozen.append(display) }
      }
      return frozen
    }
    guard !frozen.isEmpty else { throw CaptureError.noDisplays }
    return infos.compactMap { info in frozen.first { $0.info.id == info.id } }
  }

  /// Saves each display's capture as a PNG at full pixel size in `directory`. A debug command. T2.1.
  public static func debugSaveAll(to directory: URL) async throws -> [URL] {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return try await captureAll().map { display in
      let url = directory.appendingPathComponent("display-\(display.info.id)-\(display.image.width)x\(display.image.height).png")
      try writePNG(display.image, to: url)
      return url
    }
  }

  private static func capture(_ info: DisplayInfo, targets: CaptureTargets) async throws -> FrozenDisplay? {
    guard let filter = targets.filter(for: info.id) else { return nil }
    let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration(for: info))
    return FrozenDisplay(info: info, image: image)
  }

  private static func configuration(for info: DisplayInfo) -> SCStreamConfiguration {
    let configuration = SCStreamConfiguration()
    let pixels = info.pixelSize
    configuration.width = pixels.width
    configuration.height = pixels.height
    configuration.showsCursor = false
    configuration.captureResolution = .best
    configuration.ignoreShadowsDisplay = true
    return configuration
  }

  private static func backingScale(of id: CGDirectDisplayID) -> Double {
    guard let mode = CGDisplayCopyDisplayMode(id), mode.width > 0 else { return 1 }
    return max(1, Double(mode.pixelWidth) / Double(mode.width))
  }

  private static func writePNG(_ image: CGImage, to url: URL) throws {
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
      throw CocoaError(.fileWriteUnknown, userInfo: [NSURLErrorKey: url])
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown, userInfo: [NSURLErrorKey: url]) }
  }
}
