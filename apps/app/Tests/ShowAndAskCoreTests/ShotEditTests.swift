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
    #expect(MarkerNumbering.remove(id, from: redacted).hasRedactions == false)
  }
}
