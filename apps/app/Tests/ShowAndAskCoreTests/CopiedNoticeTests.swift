import ShowAndAskCore
import Testing

@Suite struct CopiedNoticeWords {
  @Test func saysWhatWasCopied() {
    #expect(CopiedNotice.text(promptCopied: true) == "Copied image and prompt")
    #expect(CopiedNotice.text(promptCopied: false) == "Copied image")
  }

  @Test func countsDownInWholeSecondsAndSaysPausedWhileHovered() {
    #expect(CopiedNotice.countdown(left: 6, paused: false) == "closes in 6s")
    #expect(CopiedNotice.countdown(left: 5.2, paused: false) == "closes in 6s")
    #expect(CopiedNotice.countdown(left: 0.4, paused: false) == "closes in 1s")
    #expect(CopiedNotice.countdown(left: -1, paused: false) == "closes in 0s")
    #expect(CopiedNotice.countdown(left: 3, paused: true) == "paused")
  }
}
