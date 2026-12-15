import ShowAndAskCore
import Testing

struct Tools {
  @Test(arguments: zip("arhntb", [Tool.arrow, .box, .highlight, .marker, .text, .redact]))
  func eachKeyPicksItsTool(key: Character, tool: Tool) {
    #expect(Tool(key: key) == tool)
    #expect(Tool(key: Character(key.uppercased())) == tool)
    #expect(tool.key == Character(key.uppercased()))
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
