import ShowAndAskCore
import Testing

struct ShotEdit {
  let base = Shot(displayID: 1, scale: 2, selection: Rect(x: 100, y: 100, width: 400, height: 300))

  @Test func addingAssignsIncreasingIDs() {
    let (one, first) = base.adding(.box(Rect(x: 120, y: 120, width: 50, height: 40)), color: .red)
    let (two, second) = one.adding(.arrow(from: Point(x: 0, y: 0), to: Point(x: 10, y: 10)), color: .blue)
    #expect(second == first + 1)
    #expect(two.annotations.map(\.id) == [first, second])
    #expect(two.nextAnnotationID == second + 1)
  }

  @Test func knowsWhenARedactionHidesPixels() {
    let (boxed, _) = base.adding(.box(Rect(x: 120, y: 120, width: 50, height: 40)), color: .red)
    #expect(boxed.hasRedactions == false)
    let (redacted, id) = boxed.adding(.redact(Rect(x: 200, y: 200, width: 50, height: 40)), color: .red)
    #expect(redacted.hasRedactions)
    #expect(redacted.removing(id).hasRedactions == false)
  }

  @Test func moveResizeRecolorAndRemove() {
    let (shot, id) = base.adding(.box(Rect(x: 120, y: 120, width: 50, height: 40)), color: .red)
    let moved = shot.moving(id, dx: 10, dy: -5)
    #expect(moved.annotations[0].shape == .box(Rect(x: 130, y: 115, width: 50, height: 40)))
    let resized = moved.resizing(id, to: Rect(x: 0, y: 0, width: 10, height: 20))
    #expect(resized.annotations[0].bounds == Rect(x: 0, y: 0, width: 10, height: 20))
    #expect(resized.recoloring(id, to: .green).annotations[0].color == .green)
    #expect(resized.removing(id).annotations.isEmpty)
    #expect(shot.moving(999, dx: 1, dy: 1) == shot)
  }

  @Test func reCroppingKeepsAnnotationsAtTheirScreenPositions() {
    let (shot, _) = base.adding(.highlight(Rect(x: 150, y: 150, width: 60, height: 20)), color: .yellow)
    let recropped = shot.recropped(to: Rect(x: 50, y: 80, width: 600, height: 400))
    #expect(recropped.selection == Rect(x: 50, y: 80, width: 600, height: 400))
    #expect(recropped.annotations == shot.annotations)
  }

  @Test func resizingAnArrowMapsItsEnds() {
    let arrow = AnnotationShape.arrow(from: Point(x: 0, y: 0), to: Point(x: 100, y: 50))
    #expect(arrow.resized(to: Rect(x: 10, y: 10, width: 200, height: 100))
      == .arrow(from: Point(x: 10, y: 10), to: Point(x: 210, y: 110)))
  }
}
