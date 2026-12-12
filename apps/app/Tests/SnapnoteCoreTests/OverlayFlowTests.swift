import SnapnoteCore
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

@Suite struct OverlayFlow {
  @Test func escCancelsFromEveryPhase() {
    var annotating = opened()
    annotating.send(.take(tight: false))
    var adjusting = dragged(to: Point(x: 600, y: 500))
    adjusting.send(.mouseUp(Point(x: 600, y: 500), tight: false))
    let machines = [opened(), opened(.window), dragged(to: Point(x: 600, y: 500)), adjusting, annotating, opened(.fullScreen)]
    #expect(machines.map(\.phase.name) == ["choosing", "choosing", "dragging", "adjusting", "annotating", "annotating"])

    for var machine in machines {
      #expect(machine.send(.cancel) == .close)
      #expect(machine.phase == .closed)
      #expect(machine.send(.copy(Shot(displayID: 1, scale: 2, selection: card.frame))) == nil)
    }
    var closed = OverlayMachine(padding: 16, snapping: true)
    #expect(closed.send(.cancel) == nil)
  }

  @Test func aClickTakesThePaddedCandidate() {
    var machine = opened()
    machine.send(.mouseDown(at(150, 150)))
    machine.send(.mouseDragged(Point(x: 152, y: 153), [], moving: false))
    let effect = machine.send(.mouseUp(Point(x: 152, y: 153), tight: false))
    let padded = Shot(displayID: main.id, scale: 2, selection: Rect(x: 84, y: 84, width: 232, height: 132))
    #expect(effect == .annotate(padded))
    #expect(machine.phase == .annotating(padded))

    var tight = opened()
    tight.send(.mouseDown(at(150, 150)))
    #expect(tight.send(.mouseUp(Point(x: 150, y: 150), tight: true)) == .annotate(Shot(displayID: main.id, scale: 2, selection: card.frame)))

    var clamped = opened(cursor: at(20, 20))
    clamped.send(.mouseDown(at(20, 20)))
    #expect(clamped.send(.mouseUp(Point(x: 20, y: 20), tight: false)) == .annotate(Shot(displayID: main.id, scale: 2, selection: Rect(x: 0, y: 0, width: 120, height: 120))))

    var returnKey = opened()
    #expect(returnKey.send(.take(tight: false)) == .annotate(padded))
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

  @Test func aDragEndsInAdjustableSelectionThatTakesOnReturn() {
    var machine = dragged(to: Point(x: 600, y: 500))
    machine.send(.mouseUp(Point(x: 600, y: 500), tight: false))
    guard case .adjusting(let adjust) = machine.phase else { Issue.record("not adjusting: \(machine.phase)"); return }
    #expect(adjust.selection == Rect(x: 400, y: 300, width: 200, height: 200))
    #expect(adjust.activeCorner == .bottomRight)
    #expect(machine.send(.take(tight: false)) == .annotate(Shot(displayID: main.id, scale: 2, selection: adjust.selection)))
  }

  @Test func holdingSpaceMovesTheWholeSelection() {
    var machine = dragged(to: Point(x: 500, y: 400))
    machine.send(.mouseDragged(Point(x: 550, y: 420), [], moving: true))
    guard case .dragging(let drag) = machine.phase else { Issue.record("not dragging"); return }
    #expect(drag.result.rect == Rect(x: 450, y: 320, width: 100, height: 100))
  }

  @Test func aClickOnAHandleKeepsTheSelectionAndMakesThatCornerActive() {
    var machine = dragged(to: Point(x: 600, y: 500))
    machine.send(.mouseUp(Point(x: 600, y: 500), tight: false))
    machine.send(.mouseDown(at(401, 302)))
    machine.send(.mouseUp(Point(x: 401, y: 302), tight: false))
    let selection = Rect(x: 400, y: 300, width: 200, height: 200)
    #expect(machine.phase == .adjusting(Adjust(display: main.id, selection: selection, activeCorner: .topLeft)))
  }

  @Test func draggingAHandleMovesOnlyItsCorner() {
    var machine = dragged(to: Point(x: 600, y: 500))
    machine.send(.mouseUp(Point(x: 600, y: 500), tight: false))
    machine.send(.mouseDown(at(600, 500)))
    machine.send(.mouseDragged(Point(x: 700, y: 650), [], moving: false))
    machine.send(.mouseUp(Point(x: 700, y: 650), tight: false))
    #expect(machine.phase == .adjusting(Adjust(display: main.id, selection: Rect(x: 400, y: 300, width: 300, height: 350), activeCorner: .bottomRight)))
  }

  @Test func theHoveredDisplayShowsTheOutlineWithNameAndSizeAndTheOthersOnlyDim() {
    let machine = opened()
    let hovered = OverlayScene(machine, display: main.id)
    #expect(hovered.outline == card.frame)
    #expect(hovered.hole == card.frame)
    #expect(hovered.label == "Card  200 × 100 pt")
    #expect(hovered.hint == .choosing(windowMode: false))
    #expect(OverlayScene(machine, display: side.id) == OverlayScene())
  }
}

private extension OverlayPhase {
  var name: String {
    switch self {
    case .closed: "closed"
    case .choosing: "choosing"
    case .dragging: "dragging"
    case .adjusting: "adjusting"
    case .annotating: "annotating"
    }
  }
}
