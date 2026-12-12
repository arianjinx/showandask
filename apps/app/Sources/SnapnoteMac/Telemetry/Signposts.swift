import Foundation
import Synchronization
import os

/// os_signpost intervals for every speed budget in section 6.
public enum Budget: String, CaseIterable, Sendable {
  case hotkeyToOverlay, returnToClipboard, overlayDismiss, axPrefetch, visionDetect

  var signpostName: StaticString {
    switch self {
    case .hotkeyToOverlay: "hotkeyToOverlay"
    case .returnToClipboard: "returnToClipboard"
    case .overlayDismiss: "overlayDismiss"
    case .axPrefetch: "axPrefetch"
    case .visionDetect: "visionDetect"
    }
  }
}

/// The most recent durations of each budget, kept for a debug timing HUD and tests.
public struct DurationRecorder: Sendable {
  public static let defaultCapacity = 200
  public let capacity: Int
  private var samples: [Budget: [Duration]] = [:]

  public init(capacity: Int = defaultCapacity) {
    self.capacity = capacity
  }

  public mutating func record(_ duration: Duration, for budget: Budget) {
    var recent = samples[budget, default: []]
    recent.append(duration)
    if recent.count > capacity { recent.removeFirst(recent.count - capacity) }
    samples[budget] = recent
  }

  public func recent(_ budget: Budget) -> [Duration] {
    samples[budget, default: []]
  }

  /// The nearest-rank 95th percentile of the recent durations, or nil with none recorded.
  public func p95(_ budget: Budget) -> Duration? {
    let sorted = recent(budget).sorted()
    guard !sorted.isEmpty else { return nil }
    let rank = Int((Double(sorted.count) * 0.95).rounded(.up))
    return sorted[rank - 1]
  }
}

public enum Signposts {
  public static let log = OSLog(subsystem: "me.arianpradana.snapnote", category: .pointsOfInterest)

  private static let starts = Mutex<[UInt64: ContinuousClock.Instant]>([:])
  private static let recorder = Mutex(DurationRecorder())

  public static func begin(_ budget: Budget) -> OSSignpostID {
    let id = OSSignpostID(log: log)
    os_signpost(.begin, log: log, name: budget.signpostName, signpostID: id)
    starts.withLock { $0[id.rawValue] = .now }
    return id
  }

  public static func end(_ budget: Budget, _ id: OSSignpostID) {
    let end = ContinuousClock.now
    os_signpost(.end, log: log, name: budget.signpostName, signpostID: id)
    guard let start = starts.withLock({ $0.removeValue(forKey: id.rawValue) }) else { return }
    recorder.withLock { $0.record(end - start, for: budget) }
  }

  /// The recent durations of `budget`, oldest first.
  public static func recent(_ budget: Budget) -> [Duration] {
    recorder.withLock { $0.recent(budget) }
  }

  /// The p95 of the recent durations of `budget`, or nil with none recorded.
  public static func p95(_ budget: Budget) -> Duration? {
    recorder.withLock { $0.p95(budget) }
  }
}
