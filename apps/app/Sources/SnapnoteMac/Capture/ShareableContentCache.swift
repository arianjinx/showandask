import CoreGraphics
import Foundation
import ScreenCaptureKit
import Synchronization

/// What a capture needs from the shareable content: each display and Snapnote's own app to exclude.
/// ScreenCaptureKit does not mark these objects Sendable, but they are never mutated after the fetch.
struct CaptureTargets: @unchecked Sendable {
  let displays: [CGDirectDisplayID: SCDisplay]
  let ownApplications: [SCRunningApplication]

  init(_ content: SCShareableContent, ownPID: pid_t) {
    displays = Dictionary(content.displays.map { ($0.displayID, $0) }, uniquingKeysWith: { first, _ in first })
    ownApplications = content.applications.filter { $0.processID == ownPID }
  }

  func covers(_ ids: [CGDirectDisplayID]) -> Bool {
    ids.allSatisfy { displays[$0] != nil }
  }

  func filter(for id: CGDirectDisplayID) -> SCContentFilter? {
    displays[id].map { SCContentFilter(display: $0, excludingApplications: ownApplications, exceptingWindows: []) }
  }
}

/// Fetching shareable content takes tens of milliseconds, too slow for the hotkey path, so the last
/// fetch is kept and refreshed in the background after each capture. CAP-1, section 12.
final class ShareableContentCache: Sendable {
  static let shared = ShareableContentCache()

  private let state = Mutex<State>(State())

  private struct State {
    var targets: CaptureTargets?
    var pending: Task<CaptureTargets, any Error>?
  }

  /// Cached targets when they include every display in `ids`; otherwise waits for a fresh fetch.
  func targets(covering ids: [CGDirectDisplayID]) async throws -> CaptureTargets {
    if let cached = state.withLock({ $0.targets }), cached.covers(ids) { return cached }
    return try await refresh().value
  }

  /// Fetching without Screen Recording permission would raise the system prompt, so it waits for the grant.
  func refreshInBackground() {
    guard CGPreflightScreenCaptureAccess() else { return }
    _ = refresh()
  }

  private func refresh() -> Task<CaptureTargets, any Error> {
    state.withLock { state in
      if let pending = state.pending { return pending }
      let task = Task.detached(priority: .utility) { [weak self] in
        defer { self?.finish() }
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false)
        let targets = CaptureTargets(content, ownPID: getpid())
        self?.store(targets)
        return targets
      }
      state.pending = task
      return task
    }
  }

  /// Forgets a fetch that has not answered, so the next caller starts a new one instead of waiting on it.
  func dropPending() {
    let dropped = state.withLock { $0.pending.take() }
    dropped?.cancel()
  }

  private func store(_ targets: CaptureTargets) {
    state.withLock { $0.targets = targets }
  }

  private func finish() {
    state.withLock { $0.pending = nil }
  }
}
