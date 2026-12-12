import AppKit
import CoreGraphics
import Foundation
import SnapnoteCore
import Synchronization

/// One on-screen window as the window server reports it, in global Quartz points.
public struct WindowRecord: Hashable, Sendable {
  public var id: CGWindowID
  public var ownerPID: pid_t
  public var ownerName: String
  public var title: String
  public var quartzFrame: CGRect
  public var layer: Int
  public var alpha: Double

  public init(id: CGWindowID, ownerPID: pid_t, ownerName: String, title: String, quartzFrame: CGRect, layer: Int, alpha: Double) {
    self.id = id
    self.ownerPID = ownerPID
    self.ownerName = ownerName
    self.title = title
    self.quartzFrame = quartzFrame
    self.layer = layer
    self.alpha = alpha
  }

  /// Parses one entry of the window info list, or nil when it lacks an id, owner or bounds.
  public init?(info: [String: Any]) {
    guard
      let id = info[kCGWindowNumber as String] as? CGWindowID,
      let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
      let bounds = info[kCGWindowBounds as String] as? NSDictionary,
      let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary)
    else { return nil }
    self.init(
      id: id, ownerPID: ownerPID,
      ownerName: info[kCGWindowOwnerName as String] as? String ?? "",
      title: info[kCGWindowName as String] as? String ?? "",
      quartzFrame: frame,
      layer: info[kCGWindowLayer as String] as? Int ?? 0,
      alpha: info[kCGWindowAlpha as String] as? Double ?? 1
    )
  }

  /// "Safari — Page title", or the app name alone when the window has no title.
  public var displayName: String {
    switch (ownerName.isEmpty, title.isEmpty) {
    case (false, false): "\(ownerName) — \(title)"
    case (true, false): title
    default: ownerName
    }
  }
}

/// The rules that turn the window server's list into snapping candidates. CAP-3.
public enum WindowCandidates {
  public static let normalLayer = 0
  public static let minimumSide = 40.0

  /// Normal-layer, visible, not tiny windows of other apps, keeping the window server's front-to-back order.
  public static func eligible(_ records: [WindowRecord], excludingPID ownPID: pid_t) -> [WindowRecord] {
    records.filter { record in
      record.layer == normalLayer && record.ownerPID != ownPID && record.alpha > 0
        && record.quartzFrame.width >= minimumSide && record.quartzFrame.height >= minimumSide
    }
  }

  /// The windows that reach `display`, front to back, in its local points and cut to its bounds.
  public static func candidates(_ records: [WindowRecord], on display: DisplayInfo, firstID: Int) -> [Candidate] {
    records
      .compactMap { record in display.clippedLocal(record.quartzFrame).map { (record, $0) } }
      .enumerated()
      .map { index, pair in Candidate(id: firstID + index, frame: pair.1, source: .window, name: pair.0.displayName) }
  }
}

/// On-screen windows as candidates, cached and refreshed when windows change. CAP-3.
/// Reads window info only; the window image call is never used.
public final class WindowList: @unchecked Sendable {
  private static let refreshNotifications: [Notification.Name] = [
    NSWorkspace.didActivateApplicationNotification,
    NSWorkspace.didLaunchApplicationNotification,
    NSWorkspace.didTerminateApplicationNotification,
    NSWorkspace.didHideApplicationNotification,
    NSWorkspace.didUnhideApplicationNotification,
    NSWorkspace.activeSpaceDidChangeNotification,
  ]

  private let records = Mutex<[WindowRecord]>([])
  private var observers: [any NSObjectProtocol] = []

  public init() {
    load()
    let center = NSWorkspace.shared.notificationCenter
    observers = Self.refreshNotifications.map { name in
      center.addObserver(forName: name, object: nil, queue: nil) { [weak self] _ in self?.load() }
    }
  }

  deinit {
    let center = NSWorkspace.shared.notificationCenter
    observers.forEach(center.removeObserver)
  }

  /// The cached window candidates on `display`, front to back, with ids from `firstID` up.
  public func candidates(on display: DisplayInfo, firstID: Int) -> [Candidate] {
    WindowCandidates.candidates(records.withLock { $0 }, on: display, firstID: firstID)
  }

  /// The frontmost cached window of another app that contains `point`, in global Quartz points.
  public func frontmost(at point: CGPoint) -> WindowRecord? {
    records.withLock { $0.first { $0.quartzFrame.contains(point) } }
  }

  /// Refreshes the cache now. Call on launch, on the hotkey and when windows change.
  public func refresh() async {
    load()
  }

  private func load() {
    let fresh = WindowCandidates.eligible(Self.onScreenRecords(), excludingPID: getpid())
    records.withLock { $0 = fresh }
  }

  static func onScreenRecords() -> [WindowRecord] {
    let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
    let info = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
    return info.compactMap(WindowRecord.init(info:))
  }
}
