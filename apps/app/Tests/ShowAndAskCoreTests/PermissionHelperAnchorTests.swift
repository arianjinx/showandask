import ShowAndAskCore
import Testing

struct PermissionHelperAnchorTests {
  let visible = Rect(x: 0, y: 25, width: 1512, height: 900)
  let panel = Size(width: 420, height: 100)

  @Test func centersOnTheContentAtTheWindowBottom() {
    let settings = Rect(x: 300, y: 100, width: 770, height: 600)
    let frame = PermissionHelperAnchor.place(panel: panel, over: settings, in: visible)
    #expect(frame.minX == 300 + 170 + (600 - 420) / 2)
    #expect(frame.maxY == 700 - 14)
    #expect(frame.size == panel)
  }

  @Test func staysInsideTheScreenWhenSettingsFillsIt() {
    let frame = PermissionHelperAnchor.place(panel: panel, over: visible, in: visible)
    #expect(visible.outset(by: -8).contains(frame))
  }

  @Test func movesBackOnScreenWhenSettingsHangsOffTheEdge() {
    let settings = Rect(x: 1300, y: 600, width: 770, height: 600)
    let frame = PermissionHelperAnchor.place(panel: panel, over: settings, in: visible)
    #expect(frame.maxX == 1512 - 8)
    #expect(frame.maxY == 925 - 8)
    let left = PermissionHelperAnchor.place(panel: panel, over: Rect(x: -600, y: 100, width: 770, height: 500), in: visible)
    #expect(left.minX == 8)
  }

  @Test func aPanelWiderThanTheScreenPinsToTheLeftEdge() {
    let frame = PermissionHelperAnchor.place(
      panel: Size(width: 2000, height: 100), over: Rect(x: 0, y: 100, width: 770, height: 500), in: visible)
    #expect(frame.minX == 8)
  }

  @Test func picksTheScreenWithTheMostOverlap() {
    let left = Rect(x: 0, y: 0, width: 1000, height: 800)
    let right = Rect(x: 1000, y: 0, width: 1000, height: 800)
    #expect(PermissionHelperAnchor.bestScreen(for: Rect(x: 800, y: 100, width: 600, height: 400), among: [left, right]) == right)
    #expect(PermissionHelperAnchor.bestScreen(for: Rect(x: 100, y: 100, width: 600, height: 400), among: [left, right]) == left)
    #expect(PermissionHelperAnchor.bestScreen(for: Rect(x: 0, y: 0, width: 1, height: 1), among: []) == nil)
  }

  @Test func onlyALargeWindowIsTheMainWindow() {
    #expect(PermissionHelperAnchor.isMainWindow(Rect(x: 0, y: 0, width: 770, height: 600)))
    #expect(PermissionHelperAnchor.isMainWindow(Rect(x: 0, y: 0, width: 300, height: 600)) == false)
    #expect(PermissionHelperAnchor.isMainWindow(Rect(x: 0, y: 0, width: 770, height: 200)) == false)
  }
}
