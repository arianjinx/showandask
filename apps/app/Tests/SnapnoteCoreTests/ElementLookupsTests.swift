import SnapnoteCore
import Testing

@Suite struct ElementLookupsSuite {
  private let front = Candidate(id: 1, frame: Rect(x: 0, y: 0, width: 400, height: 300), source: .window, name: "Front")
  private let back = Candidate(id: 2, frame: Rect(x: 0, y: 0, width: 800, height: 600), source: .window, name: "Back")

  @Test func eachWindowOnEachDisplayIsReadOnce() {
    let index = CandidateIndex([front, back])
    var lookups = ElementLookups()
    let main = DisplayPoint(display: 1, point: Point(x: 100, y: 100))
    let side = DisplayPoint(display: 2, point: Point(x: 100, y: 100))
    #expect(lookups.claim(under: main, in: index) == 1)
    #expect(lookups.claim(under: main, in: index) == nil)
    #expect(lookups.claim(under: side, in: index) == 2, "the same window id on another display is another window")
    #expect(lookups.claim(under: DisplayPoint(display: 1, point: Point(x: 600, y: 500)), in: index) == 3)
    #expect(lookups.claim(under: DisplayPoint(display: 1, point: Point(x: 900, y: 700)), in: index) == 4)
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
