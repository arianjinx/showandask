import CoreGraphics
import ShowAndAskCore
@testable import ShowAndAskMac
import Testing

@Suite struct WindowCandidateRules {
  private let ownPID: pid_t = 42
  private let display = DisplayInfo(id: 2, quartzFrame: CGRect(x: 1512, y: 0, width: 1920, height: 1080), scale: 1)

  private func window(
    _ id: CGWindowID, pid: pid_t = 7, owner: String = "Safari", title: String = "Page", frame: CGRect, layer: Int = 0, alpha: Double = 1
  ) -> WindowRecord {
    WindowRecord(id: id, ownerPID: pid, ownerName: owner, title: title, quartzFrame: frame, layer: layer, alpha: alpha)
  }

  @Test func keepsNormalVisibleWindowsOfEveryAppAndTheMenuBar() {
    let frame = CGRect(x: 1600, y: 100, width: 800, height: 600)
    let records = [
      window(1, frame: frame),
      window(2, frame: frame, layer: 25),
      window(3, pid: ownPID, owner: "ShowAndAsk", title: "Settings", frame: frame),
      window(4, frame: CGRect(x: 1600, y: 100, width: 30, height: 600)),
      window(5, frame: frame, alpha: 0),
      window(6, pid: ownPID, frame: frame, layer: 3),
      window(7, pid: 1, owner: "Window Server", title: "Menubar", frame: CGRect(x: 0, y: 0, width: 1512, height: 33), layer: 24),
      window(8, frame: frame, layer: 1001),
    ]
    #expect(WindowCandidates.eligible(records).map(\.id) == [1, 3, 7])
  }

  @Test func candidatesAreDisplayLocalFrontToBackAndCutToTheDisplay() {
    let records = [
      window(1, frame: CGRect(x: 1600, y: 100, width: 800, height: 600)),
      window(2, frame: CGRect(x: 0, y: 0, width: 1000, height: 800)),
      window(3, frame: CGRect(x: 1400, y: 900, width: 400, height: 400)),
    ]
    let candidates = WindowCandidates.candidates(records, on: display, firstID: 10)
    #expect(candidates.map(\.id) == [10, 11])
    #expect(candidates.map(\.frame) == [Rect(x: 88, y: 100, width: 800, height: 600), Rect(x: 0, y: 900, width: 288, height: 180)])
    #expect(candidates.allSatisfy { $0.source == .window && $0.parentID == nil })
  }

  @Test func namesJoinTheAppAndTheTitle() {
    #expect(window(1, owner: "Safari", title: "Page title", frame: .zero).displayName == "Safari — Page title")
    #expect(window(1, owner: "Finder", title: "", frame: .zero).displayName == "Finder")
    #expect(window(1, owner: "Window Server", title: "Menubar", frame: .zero, layer: 24).displayName == "Menu bar")
  }

  @Test func parsesTheWindowServerInfo() {
    let info: [String: Any] = [
      kCGWindowNumber as String: CGWindowID(9),
      kCGWindowOwnerPID as String: pid_t(7),
      kCGWindowOwnerName as String: "Notes",
      kCGWindowName as String: "Groceries",
      kCGWindowLayer as String: 0,
      kCGWindowAlpha as String: 1.0,
      kCGWindowBounds as String: CGRect(x: 10, y: 20, width: 300, height: 200).dictionaryRepresentation,
    ]
    #expect(
      WindowRecord(info: info)
        == WindowRecord(id: 9, ownerPID: 7, ownerName: "Notes", title: "Groceries", quartzFrame: CGRect(x: 10, y: 20, width: 300, height: 200), layer: 0, alpha: 1)
    )
    #expect(WindowRecord(info: [kCGWindowNumber as String: CGWindowID(9)]) == nil)
  }
}

@Suite struct AccessibilityTarget {
  private let ownPID: pid_t = 42
  private let point = CGPoint(x: 500, y: 400)
  private let frame = CGRect(x: 100, y: 100, width: 800, height: 600)

  private func window(_ id: CGWindowID, pid: pid_t, layer: Int = 0) -> WindowRecord {
    WindowRecord(id: id, ownerPID: pid, ownerName: "App", title: "", quartzFrame: frame, layer: layer, alpha: 1)
  }

  @Test func ownSettingsWindowInFrontIsNeverRead() {
    let records = [window(1, pid: ownPID), window(2, pid: 7)]
    #expect(AccessibilityReader.targetPID(at: point, in: records, ownPID: ownPID) == nil)
  }

  @Test func ownOverlayAboveIsLookedThroughToTheAppBelow() {
    let records = [window(1, pid: ownPID, layer: 1000), window(2, pid: 7), window(3, pid: 9)]
    #expect(AccessibilityReader.targetPID(at: point, in: records, ownPID: ownPID) == 7)
  }

  @Test func anotherAppAboveOwnWindowIsRead() {
    let records = [window(1, pid: 7), window(2, pid: ownPID)]
    #expect(AccessibilityReader.targetPID(at: point, in: records, ownPID: ownPID) == 7)
  }

  @Test func nothingUnderThePointReadsNothing() {
    let records = [window(1, pid: 7)]
    #expect(AccessibilityReader.targetPID(at: CGPoint(x: 5, y: 5), in: records, ownPID: ownPID) == nil)
  }
}
