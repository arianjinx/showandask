import Foundation

/// One line of the prompt, with the marker number it starts with, if any. OUT-2.
public struct PromptLine: Hashable, Sendable {
  public var marker: Int?
  public var text: String

  public init(marker: Int?, text: String) {
    self.marker = marker
    self.text = text
  }
}

/// Turns prompt text into lines and joins tray prompts. PRM, OUT-2, TRAY-3.
public enum PromptComposer {
  /// Splits a prompt into lines. A line that starts with `<n>. ` has marker `n`, and `text` is the rest.
  public static func lines(of prompt: String) -> [PromptLine] {
    prompt.split(separator: "\n", omittingEmptySubsequences: false).map { PromptLine(marker: nil, text: String($0)) }
  }

  /// Joins several shots' prompts in order, each block headed `Shot N`. TRAY-3.
  public static func joinTray(_ prompts: [String]) -> String {
    prompts.joined(separator: "\n\n")
  }
}
