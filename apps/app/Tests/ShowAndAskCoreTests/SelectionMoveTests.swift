import ShowAndAskCore
import Testing

private let display = Rect(x: 0, y: 0, width: 1000, height: 800)
private let start = Rect(x: 400, y: 300, width: 200, height: 100)
private let twoX = PixelGrid(scale: 2)

private func move(_ pointer: Point, press: Point = Point(x: 500, y: 350), lock: Bool = false, grid: PixelGrid = twoX, from rect: Rect = start) -> Rect {
  SelectionMove.moved(rect, press: press, pointer: pointer, lockAxis: lock, in: display, grid: grid)
}

@Suite struct SelectionMoveTests {
  @Test func movesByThePointerOffsetAndKeepsItsSize() {
    #expect(move(Point(x: 530, y: 340)) == Rect(x: 430, y: 290, width: 200, height: 100))
  }

  @Test func stopsWholeAtEachDisplayEdge() {
    #expect(move(Point(x: -900, y: 350)) == Rect(x: 0, y: 300, width: 200, height: 100))
    #expect(move(Point(x: 5000, y: 350)) == Rect(x: 800, y: 300, width: 200, height: 100))
    #expect(move(Point(x: 500, y: -900)) == Rect(x: 400, y: 0, width: 200, height: 100))
    #expect(move(Point(x: 500, y: 5000)) == Rect(x: 400, y: 700, width: 200, height: 100))
  }

  @Test func comesBackInStepAfterPushingPastAnEdge() {
    #expect(move(Point(x: -900, y: 350)).minX == 0)
    #expect(move(Point(x: 450, y: 350)) == Rect(x: 350, y: 300, width: 200, height: 100))
  }

  @Test func shiftLocksToTheLargerAxis() {
    #expect(move(Point(x: 540, y: 360), lock: true) == Rect(x: 440, y: 300, width: 200, height: 100))
    #expect(move(Point(x: 510, y: 400), lock: true) == Rect(x: 400, y: 350, width: 200, height: 100))
    #expect(move(Point(x: 540, y: 460), lock: true) == Rect(x: 400, y: 410, width: 200, height: 100))
  }

  @Test func landsOnThePixelGrid() {
    let moved = move(Point(x: 500.3, y: 350.3))
    #expect(moved == Rect(x: 400.5, y: 300.5, width: 200, height: 100))
    #expect(move(Point(x: 500.3, y: 350), grid: PixelGrid(scale: 1)).minX == 400)
  }

  @Test func aSelectionAsBigAsTheDisplayCannotMove() {
    #expect(move(Point(x: 600, y: 450), from: display) == display)
  }
}
