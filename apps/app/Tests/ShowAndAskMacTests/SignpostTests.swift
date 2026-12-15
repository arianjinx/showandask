import Testing

@testable import ShowAndAskMac

struct SignpostRecording {
  @Test func p95IsTheNearestRank() {
    var recorder = DurationRecorder()
    #expect(recorder.p95(.hotkeyToOverlay) == nil)
    for ms in 1...100 { recorder.record(.milliseconds(ms), for: .hotkeyToOverlay) }
    #expect(recorder.p95(.hotkeyToOverlay) == .milliseconds(95))
    #expect(recorder.p95(.returnToClipboard) == nil)
  }

  @Test func onlyTheRecentDurationsAreKept() {
    var recorder = DurationRecorder(capacity: 3)
    for ms in 1...5 { recorder.record(.milliseconds(ms), for: .axPrefetch) }
    #expect(recorder.recent(.axPrefetch) == [.milliseconds(3), .milliseconds(4), .milliseconds(5)])
  }

  @Test func anIntervalIsRecorded() throws {
    let before = Signposts.recent(.visionDetect).count
    let id = Signposts.begin(.visionDetect)
    Signposts.end(.visionDetect, id)
    let recent = Signposts.recent(.visionDetect)
    #expect(recent.count == before + 1)
    let last = try #require(recent.last)
    #expect(last >= .zero)
  }
}
