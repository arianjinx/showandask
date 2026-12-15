import ShowAndAskCore
import Testing

struct DragSnap {
  let display = Rect(x: 0, y: 0, width: 1440, height: 900)
  let grid = PixelGrid(scale: 2)
  let card = Candidate(id: 1, frame: Rect(x: 200, y: 200, width: 300, height: 200), source: .element, name: "Card")

  func drag(_ start: Point, _ end: Point, _ modifiers: DragModifiers = [], snapping: Bool = true) -> DragResult {
    SnapEngine.drag(
      from: start, to: end, modifiers: modifiers, candidates: [card], display: display, grid: grid, snapping: snapping)
  }

  @Test func anEdgeNearACandidateEdgeSnaps() {
    let result = drag(Point(x: 196, y: 150), Point(x: 600, y: 600))
    #expect(result.rect == Rect(x: 200, y: 150, width: 400, height: 450))
    #expect(result.guides == [SnapGuide(edge: .left, position: 200, distancePixels: 8, reason: .candidateEdge)])
    #expect(result.equalPadding == false)
  }

  @Test func equalPaddingSnapsAndIsReported() {
    let result = drag(Point(x: 184, y: 184), Point(x: 519, y: 413))
    #expect(result.rect == Rect(x: 184, y: 184, width: 332, height: 232))
    #expect(result.equalPadding)
    #expect(result.guides.count == 4)
    #expect(result.guides.allSatisfy { $0.reason == .equalPadding && $0.distancePixels == 32 })
    #expect(Set(result.guides.map(\.edge)) == Set(Edge.allCases))
  }

  @Test func commandReleasesTheSnap() {
    let raw = Rect(x: 196, y: 150, width: 404, height: 450)
    let held = drag(Point(x: 196, y: 150), Point(x: 600, y: 600), .noSnap)
    #expect(held.rect == raw)
    #expect(held.guides.isEmpty)
    #expect(held.equalPadding == false)

    let settingOff = drag(Point(x: 196, y: 150), Point(x: 600, y: 600), snapping: false)
    #expect(settingOff.rect == raw)
    #expect(settingOff.guides.isEmpty)
  }

  @Test func shiftLocksASquare() {
    #expect(drag(Point(x: 700, y: 500), Point(x: 800, y: 560), .square).rect == Rect(x: 700, y: 500, width: 100, height: 100))
    #expect(drag(Point(x: 700, y: 500), Point(x: 640, y: 420), .square).rect == Rect(x: 620, y: 420, width: 80, height: 80))
  }

  @Test func optionDrawsFromTheCenter() {
    let result = drag(Point(x: 800, y: 600), Point(x: 850, y: 630), .fromCenter)
    #expect(result.rect == Rect(x: 750, y: 570, width: 100, height: 60))
    #expect(result.rect.center == Point(x: 800, y: 600))

    let both = drag(Point(x: 800, y: 600), Point(x: 830, y: 650), [.fromCenter, .square])
    #expect(both.rect == Rect(x: 750, y: 550, width: 100, height: 100))
  }

  @Test func aTinyDragCountsAsAClick() {
    #expect(SnapEngine.isClick(from: Point(x: 100, y: 100), to: Point(x: 103.5, y: 96.5)))
    #expect(SnapEngine.isClick(from: Point(x: 100, y: 100), to: Point(x: 104, y: 100)) == false)
    #expect(SnapEngine.isClick(from: Point(x: 100, y: 100), to: Point(x: 100, y: 95)) == false)
  }

  @Test func aDragPastTheDisplayEdgeClamps() {
    let result = drag(Point(x: 1000, y: 700), Point(x: 1600, y: 1000))
    #expect(result.rect == Rect(x: 1000, y: 700, width: 440, height: 200))
    #expect(drag(Point(x: 100, y: 100), Point(x: -50, y: -80)).rect == Rect(x: 0, y: 0, width: 100, height: 100))
  }

  @Test func theSelectionLandsOnThePixelGrid() {
    let result = drag(Point(x: 700.3, y: 500.2), Point(x: 800.8, y: 560.6), .noSnap)
    #expect(result.rect == Rect(x: 700.5, y: 500, width: 100.5, height: 60.5))
  }

  @Test func fromCenterMirrorsASnap() {
    let result = drag(Point(x: 350, y: 300), Point(x: 503, y: 600), .fromCenter)
    #expect(result.rect.minX == 197)
    #expect(result.rect.maxX == 503)
    #expect(result.guides.contains { $0.edge == .left || $0.edge == .right })
  }
}
