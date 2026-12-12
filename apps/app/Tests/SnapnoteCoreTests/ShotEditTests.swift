import SnapnoteCore
import Testing

@Suite struct ShotEdit {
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
    #expect(!boxed.hasRedactions)
    let (redacted, id) = boxed.adding(.redact(Rect(x: 200, y: 200, width: 50, height: 40)), color: .red)
    #expect(redacted.hasRedactions)
    #expect(!redacted.removing(id).hasRedactions)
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

  @Test func hitTestingFollowsEachShape() {
    let arrow = AnnotationShape.arrow(from: Point(x: 0, y: 0), to: Point(x: 100, y: 0))
    #expect(arrow.contains(Point(x: 50, y: 3), tolerance: 4))
    #expect(!arrow.contains(Point(x: 50, y: 10), tolerance: 4))
    #expect(!arrow.contains(Point(x: 110, y: 0), tolerance: 4))

    let box = AnnotationShape.box(Rect(x: 0, y: 0, width: 100, height: 100))
    #expect(box.contains(Point(x: 2, y: 50), tolerance: 4))
    #expect(!box.contains(Point(x: 50, y: 50), tolerance: 4))

    let highlight = AnnotationShape.highlight(Rect(x: 0, y: 0, width: 100, height: 100))
    #expect(highlight.contains(Point(x: 50, y: 50), tolerance: 0))

    let marker = AnnotationShape.marker(center: Point(x: 50, y: 50), number: 1)
    #expect(marker.contains(Point(x: 60, y: 50), tolerance: 0))
    #expect(!marker.contains(Point(x: 80, y: 50), tolerance: 4))

    let text = AnnotationShape.text(origin: Point(x: 10, y: 10), string: "hello")
    #expect(text.contains(Point(x: 12, y: 15), tolerance: 0))
  }

  @Test func resizingAnArrowMapsItsEnds() {
    let arrow = AnnotationShape.arrow(from: Point(x: 0, y: 0), to: Point(x: 100, y: 50))
    #expect(arrow.resized(to: Rect(x: 10, y: 10, width: 200, height: 100))
      == .arrow(from: Point(x: 10, y: 10), to: Point(x: 210, y: 110)))
  }

  @Test func theTopmostAnnotationWinsAHit() {
    let rect = Rect(x: 0, y: 0, width: 50, height: 50)
    let (one, _) = base.adding(.highlight(rect), color: .red)
    let (two, top) = one.adding(.redact(rect), color: .red)
    #expect(two.annotation(at: Point(x: 10, y: 10), tolerance: 2)?.id == top)
    #expect(two.annotation(at: Point(x: 300, y: 300), tolerance: 2) == nil)
  }
}
