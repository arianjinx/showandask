import ShowAndAskCore
import Testing

@Suite struct Geometry {
  @Test func aTwoXGridRoundsEdgesToHalfPoints() {
    let grid = PixelGrid(scale: 2)
    let rect = grid.round(Rect(x: 10.3, y: 4.74, width: 100.1, height: 50))
    #expect(rect == Rect(x: 10.5, y: 4.5, width: 100, height: 50))
    #expect(grid.pixelSize(of: rect) == (200, 100))
  }
}
