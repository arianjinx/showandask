import Foundation

/// The words on the thumbnail card after a copy. OUT-3.
public enum CopiedNotice {
  /// What went to the clipboard: the image, and the prompt text when it was copied too.
  public static func text(promptCopied: Bool) -> String {
    promptCopied ? "Copied image and prompt" : "Copied image"
  }

  /// The countdown beside the buttons: whole seconds left, rounded up, or "paused" while hovered.
  public static func countdown(left: TimeInterval, paused: Bool) -> String {
    paused ? "paused" : "closes in \(max(0, Int(left.rounded(.up))))s"
  }
}
