import ShowAndAskCore
import Testing

struct CopiedNoticeWords {
  @Test func saysWhatWasCopied() {
    #expect(CopiedNotice.text(promptCopied: true, delivery: .copy, saveFailed: false) == "Copied image and prompt")
    #expect(CopiedNotice.text(promptCopied: false, delivery: .copy, saveFailed: false) == "Copied image")
  }

  @Test func saysWhereTheFileWentOrThatItWasNotSaved() {
    #expect(CopiedNotice.text(promptCopied: true, delivery: .copyAndSave, saveFailed: false) == "Copied and saved to Pictures")
    #expect(CopiedNotice.text(promptCopied: true, delivery: .copyAndSave, saveFailed: true) == "Copied, but the file wasn't saved")
    #expect(CopiedNotice.text(promptCopied: false, delivery: .save, saveFailed: false) == "Saved to Pictures › ShowAndAsk")
    #expect(CopiedNotice.text(promptCopied: false, delivery: .save, saveFailed: true) == "The file wasn't saved")
  }

  @Test func controlHeldSavesInsteadOfCopyingAndTheSettingSavesBesideACopy() {
    var settings = AppSettings()
    #expect(ShotDelivery(savesOnly: false, settings: settings) == .copy)
    #expect(ShotDelivery(savesOnly: true, settings: settings) == .save)
    settings.savePNG = true
    #expect(ShotDelivery(savesOnly: false, settings: settings) == .copyAndSave)
    #expect(ShotDelivery(savesOnly: true, settings: settings) == .save)
    #expect(ShotDelivery.copyAndSave.copies && ShotDelivery.copyAndSave.saves)
    #expect(ShotDelivery.save.copies == false && ShotDelivery.copy.saves == false)
  }

  @Test func countsDownInWholeSecondsAndSaysPausedWhileHovered() {
    #expect(CopiedNotice.countdown(left: 6, paused: false) == "closes in 6s")
    #expect(CopiedNotice.countdown(left: 5.2, paused: false) == "closes in 6s")
    #expect(CopiedNotice.countdown(left: 0.4, paused: false) == "closes in 1s")
    #expect(CopiedNotice.countdown(left: -1, paused: false) == "closes in 0s")
    #expect(CopiedNotice.countdown(left: 3, paused: true) == "paused")
  }
}
