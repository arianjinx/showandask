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
    prompt.split(separator: "\n", omittingEmptySubsequences: false).map { line(parsing: String($0)) }
  }

  /// Parses one line. `<n>. rest` and a bare `<n>.` carry marker `n`; anything else has none.
  public static func line(parsing raw: String) -> PromptLine {
    let digits = raw.prefix { $0.isASCII && $0.isNumber }
    guard !digits.isEmpty, digits.first != "0", let number = Int(digits) else { return PromptLine(marker: nil, text: raw) }
    let afterDigits = raw.dropFirst(digits.count)
    guard afterDigits.first == "." else { return PromptLine(marker: nil, text: raw) }
    let afterDot = afterDigits.dropFirst()
    if afterDot.isEmpty { return PromptLine(marker: number, text: "") }
    guard afterDot.first == " " else { return PromptLine(marker: nil, text: raw) }
    return PromptLine(marker: number, text: String(afterDot.dropFirst()))
  }

  /// The prefix a marker's prompt line starts with: `3. `. ANN-5.
  public static func prefix(for marker: Int) -> String { "\(marker). " }

  /// Joins several shots' prompts in order, each block headed `Shot N` and separated by a blank
  /// line. TRAY-3.
  public static func joinTray(_ prompts: [String]) -> String {
    prompts.enumerated().map { index, prompt in
      let body = prompt.trimmingCharacters(in: .newlines)
      let heading = "Shot \(index + 1)"
      return body.isEmpty ? heading : heading + "\n" + body
    }
    .joined(separator: "\n\n")
  }
}
