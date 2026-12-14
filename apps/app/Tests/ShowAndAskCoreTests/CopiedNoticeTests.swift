import ShowAndAskCore
import Testing

@Suite struct CopiedNoticeWords {
  @Test func saysWhatWasCopied() {
    #expect(CopiedNotice.text(promptCopied: true) == "Copied: image + prompt")
    #expect(CopiedNotice.text(promptCopied: false) == "Copied: image")
  }

  @Test func countsDownInWholeSecondsAndSaysPausedWhileHovered() {
    #expect(CopiedNotice.countdown(left: 6, paused: false) == "fades in 6s")
    #expect(CopiedNotice.countdown(left: 5.2, paused: false) == "fades in 6s")
    #expect(CopiedNotice.countdown(left: 0.4, paused: false) == "fades in 1s")
    #expect(CopiedNotice.countdown(left: -1, paused: false) == "fades in 0s")
    #expect(CopiedNotice.countdown(left: 3, paused: true) == "paused")
  }
}
