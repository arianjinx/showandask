import ShowAndAskCore
import Testing

@Suite struct Docking {
  let display = Rect(x: 0, y: 0, width: 1512, height: 982)
  let toolbar = Size(width: 320, height: 40)
  let panel = Size(width: 480, height: 140)

  private func expectOnScreenAndApart(_ chrome: DockedChrome, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(display.contains(chrome.toolbar), sourceLocation: sourceLocation)
    #expect(display.contains(chrome.panel), sourceLocation: sourceLocation)
    #expect(chrome.toolbar.intersection(chrome.panel) == nil, sourceLocation: sourceLocation)
  }

  @Test func toolbarAboveAndPanelBelowWhenThereIsRoom() {
    let selection = Rect(x: 400, y: 300, width: 500, height: 300)
    let chrome = ShowAndAskCore.Docking.place(toolbar: toolbar, panel: panel, around: selection, in: display)
    #expect(chrome.toolbar.maxY == selection.minY - ShowAndAskCore.Docking.gap)
    #expect(chrome.panel.minY == selection.maxY + ShowAndAskCore.Docking.gap)
    #expect(chrome.toolbar.minX == selection.minX)
  }

  @Test func bothStayOnScreenAtTheTopEdge() {
    for height in [100.0, 500.0, 800.0, 982.0] {
      let selection = Rect(x: 0, y: 0, width: 600, height: height)
      expectOnScreenAndApart(ShowAndAskCore.Docking.place(toolbar: toolbar, panel: panel, around: selection, in: display))
    }
    let short = ShowAndAskCore.Docking.place(
      toolbar: toolbar, panel: panel, around: Rect(x: 0, y: 0, width: 600, height: 100), in: display)
    #expect(short.toolbar.minY >= 100)
  }

  @Test func bothStayOnScreenAtTheBottomEdge() {
    for height in [100.0, 500.0, 800.0] {
      let selection = Rect(x: 1200, y: 982 - height, width: 312, height: height)
      expectOnScreenAndApart(ShowAndAskCore.Docking.place(toolbar: toolbar, panel: panel, around: selection, in: display))
    }
    let short = ShowAndAskCore.Docking.place(
      toolbar: toolbar, panel: panel, around: Rect(x: 1200, y: 882, width: 312, height: 100), in: display)
    #expect(short.panel.maxY <= 882)
  }

  @Test func aFullDisplaySelectionDocksInside() {
    let chrome = ShowAndAskCore.Docking.place(toolbar: toolbar, panel: panel, around: display, in: display)
    expectOnScreenAndApart(chrome)
    #expect(chrome.toolbar.minY < chrome.panel.minY)
  }

  @Test func aDisplayAwayFromTheOriginStillContainsBoth() {
    let tall = Rect(x: 1512, y: -200, width: 1080, height: 1920)
    let selection = Rect(x: 1600, y: -200, width: 900, height: 1920)
    let chrome = ShowAndAskCore.Docking.place(toolbar: toolbar, panel: panel, around: selection, in: tall)
    #expect(tall.contains(chrome.toolbar))
    #expect(tall.contains(chrome.panel))
    #expect(chrome.toolbar.intersection(chrome.panel) == nil)
  }
}
