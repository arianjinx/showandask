import ShowAndAskCore
import Testing

@Suite struct ElementLookupsSuite {
  private let front = Candidate(id: 1, frame: Rect(x: 0, y: 0, width: 400, height: 300), source: .window, name: "Front")
  private let back = Candidate(id: 2, frame: Rect(x: 0, y: 0, width: 800, height: 600), source: .window, name: "Back")

  @Test func eachWindowOnEachDisplayIsReadOnce() {
    let index = CandidateIndex([front, back])
    var lookups = ElementLookups()
    let main = DisplayPoint(display: 1, point: Point(x: 100, y: 100))
    let side = DisplayPoint(display: 2, point: Point(x: 100, y: 100))
    #expect(lookups.claim(under: main, in: index) == ElementLookup(number: 1, window: front.id))
    #expect(lookups.claim(under: main, in: index) == nil)
    #expect(lookups.claim(under: side, in: index) == ElementLookup(number: 2, window: front.id), "the same window id on another display is another window")
    #expect(lookups.claim(under: DisplayPoint(display: 1, point: Point(x: 600, y: 500)), in: index) == ElementLookup(number: 3, window: back.id))
    #expect(lookups.claim(under: DisplayPoint(display: 1, point: Point(x: 900, y: 700)), in: index) == ElementLookup(number: 4, window: nil))
    #expect(lookups.claim(under: DisplayPoint(display: 1, point: Point(x: 950, y: 750)), in: index) == nil)
  }

  @Test func stopsAtTheLimit() {
    var lookups = ElementLookups()
    for display in 1...UInt32(ElementLookups.limit) {
      #expect(lookups.claim(under: DisplayPoint(display: display, point: Point(x: 0, y: 0)), in: nil) != nil)
    }
    #expect(lookups.claim(under: DisplayPoint(display: 999, point: Point(x: 0, y: 0)), in: nil) == nil)
  }
}
