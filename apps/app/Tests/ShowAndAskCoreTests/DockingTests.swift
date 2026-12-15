import ShowAndAskCore
import Testing

struct Docking {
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

  @Test(arguments: [100.0, 500.0, 800.0, 982.0])
  func bothStayOnScreenAtTheTopEdge(height: Double) {
    let selection = Rect(x: 0, y: 0, width: 600, height: height)
    expectOnScreenAndApart(ShowAndAskCore.Docking.place(toolbar: toolbar, panel: panel, around: selection, in: display))
    let short = ShowAndAskCore.Docking.place(
      toolbar: toolbar, panel: panel, around: Rect(x: 0, y: 0, width: 600, height: 100), in: display)
    #expect(short.toolbar.minY >= 100)
  }

  @Test(arguments: [100.0, 500.0, 800.0])
  func bothStayOnScreenAtTheBottomEdge(height: Double) {
    let selection = Rect(x: 1200, y: 982 - height, width: 312, height: height)
    expectOnScreenAndApart(ShowAndAskCore.Docking.place(toolbar: toolbar, panel: panel, around: selection, in: display))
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

/// A 14-inch MacBook Pro: the menu bar and the notch fill the top 37 points. CAP-4.
struct HoverLabelPlacing {
  let display = Rect(x: 0, y: 0, width: 1512, height: 982)
  let band = 37.0
  let label = Size(width: 180, height: 22)
  let breadcrumb = Size(width: 240, height: 20)

  private func place(_ crop: Rect, reserved: Double? = nil) -> HoverLabelPlacement {
    HoverLabels.place(label: label, breadcrumb: breadcrumb, around: crop, in: display, reserved: reserved ?? band)
  }

  @Test func labelAboveAndBreadcrumbBelowWhenThereIsRoom() {
    let placed = place(Rect(x: 200, y: 300, width: 600, height: 400))
    #expect(placed.label == Point(x: 200, y: 272))
    #expect(placed.breadcrumb == Point(x: 200, y: 706))
  }

  @Test func aMaximizedWindowKeepsItsLabelInsideAndOffTheMenuBar() {
    let placed = place(Rect(x: 0, y: 37, width: 1512, height: 945))
    #expect(placed.label == Point(x: 0, y: 43))
    #expect(placed.breadcrumb == Point(x: 0, y: 956))
  }

  @Test func theMenuBarItselfGetsItsLabelBelowIt() {
    let placed = place(Rect(x: 0, y: 0, width: 1512, height: 37))
    #expect(placed.label == Point(x: 0, y: 43))
    #expect(placed.breadcrumb == Point(x: 0, y: 71))
  }

  @Test func aShortElementUnderTheMenuBarGetsItsLabelBelowIt() {
    let placed = place(Rect(x: 300, y: 40, width: 80, height: 18))
    #expect(placed.label == Point(x: 300, y: 64))
    #expect(placed.breadcrumb == Point(x: 300, y: 92))
  }

  @Test func theLabelStaysOnTheDisplayAtTheRightEdge() {
    #expect(place(Rect(x: 1450, y: 500, width: 62, height: 100)).label?.x == 1332)
  }

  @Test func aDisplayWithNoBandUsesItsVeryTop() {
    let placed = place(Rect(x: 0, y: 0, width: 800, height: 600), reserved: 0)
    #expect(placed.label == Point(x: 0, y: 6))
    #expect(placed.breadcrumb == Point(x: 0, y: 606))
  }

  @Test func neitherPillEverEntersTheBandOrLeavesTheDisplay() throws {
    let free = Rect(x: 0, y: band, width: display.width, height: display.height - band)
    for y in stride(from: 0.0, through: 960, by: 7) {
      for height in [4.0, 18, 37, 60, 300, 982] {
        for x in [0.0, 700, 1500] {
          let crop = Rect(x: x, y: y, width: 12, height: min(height, display.height - y))
          let placed = place(crop)
          let labelOrigin = try #require(placed.label, "crop \(crop)")
          let breadcrumbOrigin = try #require(placed.breadcrumb, "crop \(crop)")
          let pills = [Rect(origin: labelOrigin, size: label), Rect(origin: breadcrumbOrigin, size: breadcrumb)]
          for pill in pills { #expect(free.contains(pill), "crop \(crop) put a pill at \(pill)") }
        }
      }
    }
  }
}
