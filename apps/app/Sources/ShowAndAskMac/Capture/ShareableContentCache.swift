import CoreGraphics
import Foundation
import ScreenCaptureKit
import Synchronization

/// A window that tints a whole display from above the normal windows, like a screen dimmer. A capture
/// leaves its app out, so the shot shows the screen's real colors. CAP-1.
enum ScreenTint {
  static let normalLayer = 0
  static let minimumCover = 0.9

  static func isTint(layer: Int, frame: CGRect, on display: CGRect) -> Bool {
    let covered = frame.intersection(display)
    guard layer > normalLayer, !covered.isNull, display.width > 0, display.height > 0 else { return false }
    return covered.width * covered.height >= minimumCover * display.width * display.height
  }
}

/// What a capture needs from the shareable content: each display, and the apps to leave out of it:
/// ShowAndAsk itself and any app tinting that display.
/// ScreenCaptureKit does not mark these objects Sendable, but they are never mutated after the fetch.
struct CaptureTargets: @unchecked Sendable {
  let displays: [CGDirectDisplayID: SCDisplay]
  let excluded: [CGDirectDisplayID: [SCRunningApplication]]

  init(_ content: SCShareableContent, ownPID: pid_t) {
    displays = Dictionary(content.displays.map { ($0.displayID, $0) }, uniquingKeysWith: { first, _ in first })
    let own = content.applications.filter { $0.processID == ownPID }
    excluded = displays.mapValues { display in
      let tints = content.windows.compactMap { window -> SCRunningApplication? in
        guard let app = window.owningApplication, app.processID != ownPID, window.isOnScreen,
          ScreenTint.isTint(layer: window.windowLayer, frame: window.frame, on: display.frame)
        else { return nil }
        return app
      }
      var seen: Set<pid_t> = []
      return (own + tints).filter { seen.insert($0.processID).inserted }
    }
  }

  func covers(_ ids: [CGDirectDisplayID]) -> Bool {
    ids.allSatisfy { displays[$0] != nil }
  }

  func filter(for id: CGDirectDisplayID) -> SCContentFilter? {
    displays[id].map { SCContentFilter(display: $0, excludingApplications: excluded[id] ?? [], exceptingWindows: []) }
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
