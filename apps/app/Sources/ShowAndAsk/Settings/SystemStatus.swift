import Foundation
import Observation
import ShowAndAskMac

/// What macOS currently allows: the permissions granted and whether its own screenshot keys are on.
/// Polled, since macOS posts no notice for either. Fast while a ShowAndAsk window is open, so the
/// keys step confirms within 2 s of the user unticking the boxes. ONB-2, T1.4.
@Observable
final class SystemStatus {
  static let shared = SystemStatus()

  private static let watchingInterval: TimeInterval = 0.5
  private static let idleInterval: TimeInterval = 1.5

  private(set) var systemKeysOn = SystemScreenshotKeys.anyEnabled()
  private(set) var granted = SystemStatus.readGranted()

  @ObservationIgnored private var timer: Timer?
  @ObservationIgnored private var watchers = 0

  func missing(_ permission: Permission) -> Bool { !granted.contains(permission) }

  func refresh() {
    let keys = SystemScreenshotKeys.anyEnabled()
    if keys != systemKeysOn { systemKeysOn = keys }
    let now = Self.readGranted()
    if now != granted { granted = now }
  }

  /// Starts polling. Call once at launch.
  func start() { schedule() }

  /// A window that shows live status polls faster while it is open. Balance each call with `endWatching`.
  func beginWatching() {
    watchers += 1
    refresh()
    schedule()
  }

  func endWatching() {
    watchers = max(0, watchers - 1)
    schedule()
  }

  private func schedule() {
    let interval = watchers > 0 ? Self.watchingInterval : Self.idleInterval
    guard timer?.timeInterval != interval else { return }
    timer?.invalidate()
    let next = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.refresh() }
    }
    next.tolerance = interval / 5
    RunLoop.main.add(next, forMode: .common)
    timer = next
  }

  private static func readGranted() -> Set<Permission> { Set(Permission.allCases.filter(\.isGranted)) }
}
