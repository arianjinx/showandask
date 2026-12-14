import AppKit
import ApplicationServices
import Foundation
import ScreenCaptureKit

/// Notices the moment a permission turns on. Accessibility is live in the running process, so the
/// grant is enough. Screen Recording may need a relaunch before capture works, so a granted
/// preflight is checked with a real fetch. ONB-3.
@MainActor
public final class PermissionWatcher {
  public enum Outcome: Sendable, Equatable {
    case granted
    /// Preflight says yes but capture still fails: the app must restart.
    case needsRelaunch
  }

  private static let accessibilityChanged = Notification.Name("com.apple.accessibility.api")
  /// The trusted flag updates after the notice, so wait before reading it.
  private static let settleDelay: Duration = .milliseconds(250)

  private let permission: Permission
  private let onOutcome: (Outcome) -> Void
  private var timer: Timer?
  private var observer: (any NSObjectProtocol)?
  private var probing = false
  private var reported: Outcome?

  public init(_ permission: Permission, onOutcome: @escaping (Outcome) -> Void) {
    self.permission = permission
    self.onOutcome = onOutcome
  }

  public func start() {
    stop()
    reported = nil
    if permission == .accessibility {
      observer = DistributedNotificationCenter.default().addObserver(
        forName: Self.accessibilityChanged, object: nil, queue: .main
      ) { [weak self] _ in
        Task { @MainActor in
          try? await Task.sleep(for: PermissionWatcher.settleDelay)
          self?.check()
        }
      }
    }
    let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.check() }
    }
    timer.tolerance = 0.1
    RunLoop.main.add(timer, forMode: .common)
    self.timer = timer
  }

  public func stop() {
    timer?.invalidate()
    timer = nil
    if let observer { DistributedNotificationCenter.default().removeObserver(observer) }
    observer = nil
  }

  private func check() {
    guard permission.isGranted else { return }
    switch permission {
    case .accessibility: report(.granted)
    case .screenRecording: probeCapture()
    }
  }

  private func probeCapture() {
    guard !probing else { return }
    probing = true
    Task { @MainActor in
      let works = await Self.captureWorks()
      probing = false
      report(works ? .granted : .needsRelaunch)
    }
  }

  private nonisolated static func captureWorks() async -> Bool {
    (try? await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)) != nil
  }

  private func report(_ outcome: Outcome) {
    guard reported != outcome else { return }
    reported = outcome
    onOutcome(outcome)
  }
}
