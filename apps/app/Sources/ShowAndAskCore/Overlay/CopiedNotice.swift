import Foundation

/// The words on the thumbnail card after a copy. OUT-3.
public enum CopiedNotice {
  /// What went to the clipboard: the image, and the prompt text when it was copied too.
  /// It also says where the file went when the shot was saved, and when saving it failed. OUT-4.
  public static func text(promptCopied: Bool, delivery: ShotDelivery, saveFailed: Bool) -> String {
    switch (delivery, saveFailed) {
    case (.copy, _): promptCopied ? "Copied image and prompt" : "Copied image"
    case (.copyAndSave, false): "Copied and saved to Pictures"
    case (.copyAndSave, true): "Copied, but the file wasn't saved"
    case (.save, false): "Saved to Pictures › ShowAndAsk"
    case (.save, true): "The file wasn't saved"
    }
  }

  /// The countdown beside the buttons: whole seconds left, rounded up, or "paused" while hovered.
  public static func countdown(left: TimeInterval, paused: Bool) -> String {
    paused ? "paused" : "closes in \(max(0, Int(left.rounded(.up))))s"
  }
}
