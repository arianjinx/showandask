import ShowAndAskCore
import Testing

@Suite struct Tools {
  @Test func eachKeyPicksItsTool() {
    let expected: [Character: Tool] = ["a": .arrow, "r": .box, "h": .highlight, "n": .marker, "t": .text, "b": .redact]
    for (key, tool) in expected {
      #expect(Tool(key: key) == tool)
      #expect(Tool(key: Character(key.uppercased())) == tool)
      #expect(tool.key == Character(key.uppercased()))
    }
    #expect(Tool(key: "x") == nil)
    #expect(Tool(key: "c") == nil)
    #expect(Tool.initial == .arrow)
  }

  @Test func cCyclesFourColors() {
    var color = MarkColor.initial
    var seen: [MarkColor] = []
    for _ in 0..<4 {
      seen.append(color)
      color = color.next
    }
    #expect(seen == [.red, .yellow, .blue, .green])
    #expect(color == .red)
  }
}
