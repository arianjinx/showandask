import ShowAndAskCore
import Testing

@Suite struct SelectionGrab {
  private let selection = Rect(x: 100, y: 100, width: 400, height: 300)

  private func grab(_ x: Double, _ y: Double) -> Set<Edge>? {
    SelectionHandle.at(Point(x: x, y: y), on: selection, reach: 8)?.edges
  }

  @Test func cornersGrabBothSidesFromInsideOrOutside() {
    #expect(grab(100, 100) == [.left, .top])
    #expect(grab(94, 95) == [.left, .top])
    #expect(grab(506, 104) == [.right, .top])
    #expect(grab(497, 397) == [.right, .bottom])
    #expect(grab(104, 407) == [.left, .bottom])
  }

  @Test func aSideGrabsAnywhereAlongItsLength() {
    #expect(grab(300, 100) == [.top])
    #expect(grab(150, 94) == [.top])
    #expect(grab(505, 250) == [.right])
    #expect(grab(450, 395) == [.bottom])
    #expect(grab(103, 120) == [.left])
  }

  @Test func theInsideAndTheFarOutsideGrabNothing() {
    #expect(grab(300, 250) == nil)
    #expect(grab(110, 110) == nil)
    #expect(grab(91, 250) == nil)
    #expect(grab(300, 409) == nil)
  }

  @Test func onATinySelectionTheNearerSideWins() {
    let tiny = Rect(x: 100, y: 100, width: 10, height: 10)
    #expect(SelectionHandle.at(Point(x: 103, y: 108), on: tiny, reach: 8)?.edges == [.left, .bottom])
    #expect(SelectionHandle.at(Point(x: 108, y: 103), on: tiny, reach: 8)?.edges == [.right, .top])
  }
}
