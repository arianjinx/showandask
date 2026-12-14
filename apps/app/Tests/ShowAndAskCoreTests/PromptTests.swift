import ShowAndAskCore
import Testing

@Suite struct Prompt {
  @Test func linesStartingWithANumberCarryTheirMarker() {
    let lines = PromptComposer.lines(of: "Fix these:\n1. the button\n12. the label\n3.\n4.no space\n05. zero\n")
    #expect(lines == [
      PromptLine(marker: nil, text: "Fix these:"),
      PromptLine(marker: 1, text: "the button"),
      PromptLine(marker: 12, text: "the label"),
      PromptLine(marker: 3, text: ""),
      PromptLine(marker: nil, text: "4.no space"),
      PromptLine(marker: nil, text: "05. zero"),
      PromptLine(marker: nil, text: ""),
    ])
  }

  @Test func trayJoinsBlocksHeadedShotN() {
    let joined = PromptComposer.joinTray(["1. fix the button\n", "make it blue", ""])
    #expect(joined == "Shot 1\n1. fix the button\n\nShot 2\nmake it blue\n\nShot 3")
    #expect(PromptComposer.joinTray([]) == "")
  }
}
