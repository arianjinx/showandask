import ShowAndAskCore
import Testing

private let main = OverlayDisplay(id: 1, bounds: Rect(x: 0, y: 0, width: 1440, height: 900), grid: PixelGrid(scale: 2))
private let side = OverlayDisplay(id: 2, bounds: Rect(x: 0, y: 0, width: 1920, height: 1080), grid: PixelGrid(scale: 1))
private let window = Candidate(id: 1, frame: Rect(x: 50, y: 50, width: 800, height: 600), source: .window, name: "Browser")
private let card = Candidate(id: 100, frame: Rect(x: 100, y: 100, width: 200, height: 100), source: .element, name: "Card", parentID: 1)
private let cornerCard = Candidate(id: 101, frame: Rect(x: 4, y: 4, width: 100, height: 100), source: .element, name: "Corner")

private func at(_ x: Double, _ y: Double, on display: OverlayDisplay = main) -> DisplayPoint {
  DisplayPoint(display: display.id, point: Point(x: x, y: y))
}

private func opened(_ mode: CaptureMode = .area, cursor: DisplayPoint = at(150, 150)) -> OverlayMachine {
  var machine = OverlayMachine(padding: 16, snapping: true)
  machine.send(.open(mode, displays: [main, side], cursor: cursor))
  machine.send(.candidatesArrived([window, card, cornerCard], display: main.id))
  return machine
}

private func dragged(to point: Point) -> OverlayMachine {
  var machine = opened()
  machine.send(.mouseDown(at(400, 300)))
  machine.send(.mouseDragged(point, [], moving: false))
  return machine
}

private func opened(commandHeld: Bool) -> OverlayMachine {
  var machine = OverlayMachine(padding: 16, snapping: true)
  machine.send(.open(.area, displays: [main, side], cursor: at(150, 150), commandHeld: commandHeld))
  machine.send(.candidatesArrived([window, card, cornerCard], display: main.id))
  return machine
}

struct OverlayFlow {
  @Test func escCancelsFromEveryPhase() {
    var annotating = opened()
    annotating.send(.take(option: false))
    var drawn = dragged(to: Point(x: 600, y: 500))
    drawn.send(.mouseUp(Point(x: 600, y: 500), option: false))
    let machines = [opened(), opened(.window), dragged(to: Point(x: 600, y: 500)), drawn, annotating, opened(.fullScreen)]
    #expect(machines.map(\.phase.name) == ["choosing", "choosing", "dragging", "annotating", "annotating", "annotating"])

    for var machine in machines {
      #expect(machine.send(.cancel) == .close)
      #expect(machine.phase == .closed)
      #expect(machine.send(.copy(Shot(displayID: 1, scale: 2, selection: card.frame))) == nil)
    }
    var closed = OverlayMachine(padding: 16, snapping: true)
    #expect(closed.send(.cancel) == nil)
  }

  @Test func aClickTakesTheTightCandidate() {
    var machine = opened()
    machine.send(.mouseDown(at(150, 150)))
    machine.send(.mouseDragged(Point(x: 152, y: 153), [], moving: false))
    let effect = machine.send(.mouseUp(Point(x: 152, y: 153), option: false))
    let tight = Shot(displayID: main.id, scale: 2, selection: card.frame)
    #expect(effect == .annotate(tight))
    #expect(machine.phase == .annotating(tight))

    var returnKey = opened()
    #expect(returnKey.send(.take(option: false)) == .annotate(tight))
  }

  @Test func optionClickTakesThePaddedCandidateClampedToTheDisplay() {
    var option = opened()
    option.send(.mouseDown(at(150, 150)))
    let padded = Shot(displayID: main.id, scale: 2, selection: Rect(x: 84, y: 84, width: 232, height: 132))
    #expect(option.send(.mouseUp(Point(x: 150, y: 150), option: true)) == .annotate(padded))

    var clamped = opened(cursor: at(20, 20))
    clamped.send(.mouseDown(at(20, 20)))
    #expect(clamped.send(.mouseUp(Point(x: 20, y: 20), option: true)) == .annotate(Shot(displayID: main.id, scale: 2, selection: Rect(x: 0, y: 0, width: 120, height: 120))))

    var returnKey = opened()
    #expect(returnKey.send(.take(option: true)) == .annotate(padded))
  }

  @Test func aSecondHotkeyIsIgnoredExceptFullScreen() {
    var machine = opened()
    let choosing = machine.phase
    #expect(machine.send(.open(.area, displays: [main], cursor: at(10, 10))) == nil)
    #expect(machine.send(.open(.window, displays: [main], cursor: at(10, 10))) == nil)
    #expect(machine.phase == choosing)

    let wholeSide = Shot(displayID: side.id, scale: 1, selection: side.bounds)
    #expect(machine.send(.open(.fullScreen, displays: [], cursor: at(500, 500, on: side))) == .annotate(wholeSide))
    #expect(machine.phase == .annotating(wholeSide))
    #expect(machine.send(.open(.area, displays: [main], cursor: at(10, 10))) == nil)
    #expect(machine.phase == .annotating(wholeSide))
  }

  @Test func releasingADragAnnotatesTheSelection() {
    var machine = dragged(to: Point(x: 600, y: 500))
    let drawn = Shot(displayID: main.id, scale: 2, selection: Rect(x: 400, y: 300, width: 200, height: 200))
    #expect(machine.send(.mouseUp(Point(x: 600, y: 500), option: false)) == .annotate(drawn))
    #expect(machine.phase == .annotating(drawn))
  }

  @Test func releasingAFlatDragCountsAsAClick() {
    var machine = dragged(to: Point(x: 460, y: 300))
    #expect(machine.send(.mouseUp(Point(x: 460, y: 300), option: false)) == .annotate(Shot(displayID: main.id, scale: 2, selection: card.frame)))
  }

  @Test func lateCandidatesKeepTheOutlinedLevel() {
    var machine = opened()
    machine.send(.parent)
    let late = Candidate(id: 1_010_000, frame: Rect(x: 120, y: 120, width: 60, height: 60), source: .element, name: "")
    machine.send(.elementsArrived([late], window: window.id, display: main.id))
    guard case .choosing(let hover) = machine.phase else { Issue.record("not choosing"); return }
    #expect(hover.pick.stack.map(\.id) == [late.id, card.id, window.id])
    #expect(hover.pick.current == window)
  }

  @Test func holdingSpaceMovesTheWholeSelection() {
    var machine = dragged(to: Point(x: 500, y: 400))
    machine.send(.mouseDragged(Point(x: 550, y: 420), [], moving: true))
    guard case .dragging(let drag) = machine.phase else { Issue.record("not dragging"); return }
    #expect(drag.result.rect == Rect(x: 450, y: 320, width: 100, height: 100))
  }

  @Test func theHoveredDisplayShowsTheOutlineWithNameAndSizeAndTheOthersOnlyDim() {
    let machine = opened()
    let hovered = OverlayScene(machine, display: main.id)
    #expect(hovered.outline == card.frame)
    #expect(hovered.hole == card.frame)
    #expect(hovered.label == "Card  200 × 100 pt")
    #expect(hovered.breadcrumb == ["Browser", "Card"])
    #expect(hovered.hint == .choosing(windowMode: false, paddingOn: false))
    #expect(OverlayScene(machine, display: side.id) == OverlayScene())
  }

  @Test func hoverShowsTheTightCropAndHoldingOptionPreviewsThePadding() {
    var machine = opened()
    let tight = OverlayScene(machine, display: main.id)
    #expect(tight.crop == card.frame)
    #expect(tight.outline == card.frame)
    machine.send(.optionChanged(true))
    let padded = OverlayScene(machine, display: main.id)
    #expect(padded.crop == Rect(x: 84, y: 84, width: 232, height: 132))
    #expect(padded.label == "Card  232 × 132 pt")
    machine.send(.mouseMoved(at(160, 160)))
    #expect(OverlayScene(machine, display: main.id).crop == padded.crop)
    machine.send(.optionChanged(false))
    #expect(OverlayScene(machine, display: main.id).crop == card.frame)
  }

  @Test func pressingPAddsPaddingWithoutHoldingOption() {
    var machine = opened()
    machine.send(.togglePadding)
    let padded = Rect(x: 84, y: 84, width: 232, height: 132)
    #expect(OverlayScene(machine, display: main.id).crop == padded)
    #expect(OverlayScene(machine, display: main.id).hint == .choosing(windowMode: false, paddingOn: true))
    machine.send(.optionChanged(true))
    #expect(OverlayScene(machine, display: main.id).crop == card.frame)
    machine.send(.optionChanged(false))
    #expect(OverlayScene(machine, display: main.id).crop == padded)
    machine.send(.mouseDown(at(160, 160)))
    let shot = machine.send(.mouseUp(Point(x: 160, y: 160), option: false))
    #expect(shot == .annotate(Shot(displayID: main.id, scale: 2, selection: padded)))
  }

  @Test func pressingPAgainTakesThePaddingAway() {
    var machine = opened()
    machine.send(.togglePadding)
    machine.send(.togglePadding)
    #expect(OverlayScene(machine, display: main.id).crop == card.frame)
  }

  @Test func paddingLastsOnlyUntilTheOverlayCloses() {
    var machine = opened()
    machine.send(.togglePadding)
    machine.send(.cancel)
    machine.send(.open(.area, displays: [main, side], cursor: at(150, 150)))
    machine.send(.candidatesArrived([window, card, cornerCard], display: main.id))
    #expect(OverlayScene(machine, display: main.id).crop == card.frame)
  }

  @Test func thePaddedCropIsClampedToTheDisplayLikeTheClick() {
    var machine = opened(cursor: at(20, 20))
    #expect(OverlayScene(machine, display: main.id).crop == cornerCard.frame)
    machine.send(.togglePadding)
    #expect(OverlayScene(machine, display: main.id).crop == Rect(x: 0, y: 0, width: 120, height: 120))
  }

  @Test func neighborsAreTheAncestorsAndTheSiblingsButNeverTheHoveredOrItsKin() {
    let machine = opened()
    let scene = OverlayScene(machine, display: main.id)
    #expect(scene.neighbors == [window.frame])
    #expect(scene.neighbors.contains(card.frame) == false)
    let windowMode = opened(.window)
    #expect(OverlayScene(windowMode, display: main.id).neighbors.isEmpty)
  }

  @Test func theLoupeAndPaddingLabelsReadAsInTheDesign() {
    #expect(OverlayScene.coordinates(Point(x: 980.4, y: 549.6)) == "x 980   y 550")
    #expect(OverlayScene.equalPaddingLabel(pixels: 20) == "Equal padding · 20 px")
    #expect(OverlayScene.equalPaddingLabel(pixels: nil) == "Equal padding")
  }

  @Test func anEqualPaddingDragReportsItsDistanceForTheLabel() {
    var machine = opened()
    machine.send(.mouseDown(at(68, 68)))
    machine.send(.mouseDragged(Point(x: 332, y: 232), [], moving: false))
    let scene = OverlayScene(machine, display: main.id)
    #expect(scene.equalPadding)
    #expect(scene.equalPaddingPixels == 64)
  }

  @Test func draggingShowsTheDragHintWithItsFiveKeys() {
    let scene = OverlayScene(dragged(to: Point(x: 600, y: 500)), display: main.id)
    #expect(scene.hint == .dragging)
    #expect(scene.equalPaddingPixels == nil)
    #expect(scene.hint?.items.map(\.key) == ["⇧", "⌥", "Space", "⌘", "esc"])
    #expect(scene.hint?.items.map(\.action) == ["Square", "From center", "Move", "No snapping", "Cancel"])
  }

  @Test func theHoverHintsKeepTheCap8Wording() {
    let element = OverlayScene.Hint.choosing(windowMode: false, paddingOn: false).items
    #expect(element.map(\.key) == ["⏎", "⌘ click", "drag", "↑↓", "P", "esc"])
    #expect(element.map(\.action) == ["Take element", "Whole window", "Draw area", "Outer or inner", "Add padding", "Cancel"])
    #expect(OverlayScene.Hint.choosing(windowMode: false, paddingOn: true).items[4] == HintItem("P", "No padding"))
    #expect(OverlayScene.Hint.choosing(windowMode: true, paddingOn: false).items.first == HintItem("⏎", "Take window"))
  }
}

struct WindowPeekFlow {
  @Test func holdingCommandOutlinesTheWholeWindowAndReleasingRestoresTheElement() {
    var machine = opened()
    #expect(OverlayScene(machine, display: main.id).outline == card.frame)
    machine.send(.commandChanged(true))
    let peeking = OverlayScene(machine, display: main.id)
    #expect(peeking.outline == window.frame)
    #expect(peeking.label == "Browser  800 × 600 pt")
    machine.send(.mouseMoved(at(160, 160)))
    #expect(OverlayScene(machine, display: main.id).outline == window.frame)
    machine.send(.commandChanged(false))
    #expect(OverlayScene(machine, display: main.id).outline == card.frame)
  }

  @Test func commandClickTakesTheWholeWindow() {
    var machine = opened()
    machine.send(.commandChanged(true))
    machine.send(.mouseDown(at(150, 150)))
    #expect(machine.send(.mouseUp(Point(x: 150, y: 150), option: false)) == .annotate(Shot(displayID: main.id, scale: 2, selection: window.frame)))
  }

  @Test func commandHeldFromTheHotkeyDoesNotPeekUntilReleasedOnce() {
    var machine = opened(commandHeld: true)
    #expect(OverlayScene(machine, display: main.id).outline == card.frame)
    machine.send(.commandChanged(true))
    #expect(OverlayScene(machine, display: main.id).outline == card.frame)
    machine.send(.commandChanged(false))
    machine.send(.commandChanged(true))
    #expect(OverlayScene(machine, display: main.id).outline == window.frame)
    #expect(OverlayScene(opened(commandHeld: false), display: main.id).outline == card.frame)
  }

  @Test func commandDragStillDrawsAnArea() {
    var machine = opened()
    machine.send(.commandChanged(true))
    machine.send(.mouseDown(at(400, 300)))
    machine.send(.mouseDragged(Point(x: 600, y: 500), [.noSnap], moving: false))
    let drawn = Shot(displayID: main.id, scale: 2, selection: Rect(x: 400, y: 300, width: 200, height: 200))
    #expect(machine.send(.mouseUp(Point(x: 600, y: 500), option: false)) == .annotate(drawn))
  }

  @Test func aClickOnNothingKeepsThePeekState() {
    var machine = opened()
    machine.send(.commandChanged(true))
    machine.send(.mouseMoved(at(1000, 800)))
    machine.send(.mouseDown(at(1000, 800)))
    machine.send(.mouseUp(Point(x: 1000, y: 800), option: false))
    guard case .choosing(let hover) = machine.phase else { Issue.record("not choosing"); return }
    #expect(hover.peek == .on)
  }

  @Test func labelOffersTheWindowChipOnlyOverAnElement() {
    var machine = opened()
    #expect(OverlayScene(machine, display: main.id).labelChips == ["click", "⌘ window"])
    machine.send(.commandChanged(true))
    #expect(OverlayScene(machine, display: main.id).labelChips == ["click"])
    machine.send(.commandChanged(false))
    machine.send(.toggleWindowMode)
    #expect(OverlayScene(machine, display: main.id).labelChips == ["click"])
    machine.send(.toggleWindowMode)
    machine.send(.mouseMoved(at(700, 600)))
    #expect(OverlayScene(machine, display: main.id).labelChips == ["click"])
  }

  @Test func elementModeHintListsCommandClickForWholeWindow() {
    let items = OverlayScene.Hint.choosing(windowMode: false, paddingOn: false).items
    #expect(items[1] == HintItem("⌘ click", "Whole window"))
    #expect(items.contains(where: { $0.key == "Space" }) == false)
    #expect(OverlayScene.Hint.choosing(windowMode: true, paddingOn: false).items.map(\.key) == ["⏎", "drag", "Space", "P", "esc"])
  }
}

private extension OverlayPhase {
  var name: String {
    switch self {
    case .closed: "closed"
    case .choosing: "choosing"
    case .dragging: "dragging"
    case .annotating: "annotating"
    }
  }
}
