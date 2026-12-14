import ShowAndAskCore
import Testing

@Suite struct Nudge {
  let display = Rect(x: 0, y: 0, width: 1440, height: 900)
  let grid = PixelGrid(scale: 2)
  let selection = Rect(x: 100, y: 100, width: 200, height: 100)

  func nudge(_ rect: Rect, _ edge: Edge, _ points: Double) -> Rect {
    SnapEngine.nudge(rect, edge: edge, by: points, display: display, grid: grid)
  }

  @Test func arrowsMoveTheActiveEdgeOnThePixelGrid() {
    #expect(nudge(selection, .right, SnapEngine.nudgeStep) == Rect(x: 100, y: 100, width: 201, height: 100))
    #expect(nudge(selection, .left, -SnapEngine.largeNudgeStep) == Rect(x: 90, y: 100, width: 210, height: 100))
    #expect(nudge(selection, .top, 1) == Rect(x: 100, y: 101, width: 200, height: 99))
    #expect(nudge(Rect(x: 100.3, y: 100, width: 200, height: 100), .bottom, 1) == Rect(x: 100.5, y: 100, width: 200, height: 101))
  }

  @Test func aNudgeStopsAtTheDisplayEdge() {
    #expect(nudge(Rect(x: 5, y: 100, width: 200, height: 100), .left, -10) == Rect(x: 0, y: 100, width: 205, height: 100))
    #expect(nudge(Rect(x: 1300, y: 100, width: 135, height: 100), .right, 10) == Rect(x: 1300, y: 100, width: 140, height: 100))
  }

  @Test func aNudgeNeverInvertsTheSelection() {
    let thin = Rect(x: 100, y: 100, width: 4, height: 100)
    #expect(nudge(thin, .left, 10) == Rect(x: 103.5, y: 100, width: 0.5, height: 100))
    #expect(nudge(thin, .right, -10) == Rect(x: 100, y: 100, width: 0.5, height: 100))
  }
}
