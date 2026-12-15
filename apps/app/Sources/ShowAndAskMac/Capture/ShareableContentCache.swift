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

/// Which of ShowAndAsk's own windows a capture shows: its menu bar icon and its normal windows, such as
/// Settings, About and onboarding. The overlay, the thumbnail, the permission card and open menus sit on
/// other levels and stay out, so a shot never shows the tool taking it. CAP-1.
enum OwnWindows {
  static let normalLayer = 0
  static let statusItemLayer = Int(CGWindowLevelForKey(.statusWindow))

  static func showsInCapture(layer: Int) -> Bool {
    layer == normalLayer || layer == statusItemLayer
  }
}

/// What a capture needs from the shareable content: each display, and the windows to leave out of it:
/// ShowAndAsk's capture tools and any window tinting that display.
/// ScreenCaptureKit does not mark these objects Sendable, but they are never mutated after the fetch.
struct CaptureTargets: @unchecked Sendable {
  let displays: [CGDirectDisplayID: SCDisplay]
  let excluded: [CGDirectDisplayID: [SCWindow]]
  let tools: Set<CGWindowID>

  init(_ content: SCShareableContent, ownPID: pid_t) {
    displays = Dictionary(content.displays.map { ($0.displayID, $0) }, uniquingKeysWith: { first, _ in first })
    let own = content.windows.filter { $0.owningApplication?.processID == ownPID }
    let toolWindows = own.filter { !OwnWindows.showsInCapture(layer: $0.windowLayer) }
    tools = Set(toolWindows.map(\.windowID))
    excluded = displays.mapValues { display in
      toolWindows + content.windows.filter { window in
        guard let app = window.owningApplication, app.processID != ownPID, window.isOnScreen else { return false }
        return ScreenTint.isTint(layer: window.windowLayer, frame: window.frame, on: display.frame)
      }
    }
  }

  /// True when every display in `ids` is known, and so is every ShowAndAsk tool window on screen, so a
  /// tool made after the last fetch, such as a new thumbnail, cannot slip into the shot.
  func covers(_ ids: [CGDirectDisplayID], toolsOnScreen: Set<CGWindowID>) -> Bool {
    ids.allSatisfy { displays[$0] != nil } && toolsOnScreen.isSubset(of: tools)
  }

  func filter(for id: CGDirectDisplayID) -> SCContentFilter? {
    displays[id].map { SCContentFilter(display: $0, excludingWindows: excluded[id] ?? []) }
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

  /// Cached targets when they include every display in `ids` and every ShowAndAsk tool window on screen;
  /// otherwise waits for a fresh fetch.
  func targets(covering ids: [CGDirectDisplayID]) async throws -> CaptureTargets {
    let ownPID = getpid()
    let toolsOnScreen = Set(
      WindowList.onScreenRecords().filter { $0.ownerPID == ownPID && !OwnWindows.showsInCapture(layer: $0.layer) }.map(\.id))
    if let cached = state.withLock({ $0.targets }), cached.covers(ids, toolsOnScreen: toolsOnScreen) { return cached }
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
