import ShowAndAskCore
import Testing

/// The owner's 1920 × 1080 display as the window server listed it, front to back: full-screen apps
/// stacked on top of a smaller Amp window and System Settings that nobody can see.
enum OwnersDesk {
  private static let layout: [(String, Rect)] = [
    ("Rex", Rect(x: 0, y: 30, width: 1920, height: 1050)),
    ("Amp", Rect(x: 0, y: 30, width: 1920, height: 1050)),
    ("Amp", Rect(x: 204, y: 80, width: 1512, height: 949)),
    ("Claude Duet", Rect(x: 0, y: 30, width: 1920, height: 1050)),
    ("Notion", Rect(x: 0, y: 30, width: 1920, height: 1050)),
    ("Notion", Rect(x: 0, y: 30, width: 1920, height: 1050)),
    ("Aside", Rect(x: 0, y: 30, width: 1920, height: 1050)),
    ("Claude", Rect(x: 0, y: 30, width: 1920, height: 1050)),
    ("Finder", Rect(x: 0, y: 30, width: 960, height: 1050)),
    ("System Settings", Rect(x: 0, y: 80, width: 740, height: 949)),
    ("Mail", Rect(x: 0, y: 30, width: 1920, height: 1049)),
    ("WhatsApp", Rect(x: 0, y: 30, width: 1920, height: 1050)),
  ]

  static let windows = layout.enumerated().map { index, entry in
    Candidate(id: 1 + index, frame: entry.1, source: .window, name: entry.0)
  }
  static let rex = windows[0]
  static let hiddenAmp = windows[2]
}

@Suite struct Occlusion {
  @Test func theOwnersDeskOutlinesTheFrontWindowNotTheSmallerOneBehindIt() {
    let index = CandidateIndex(OwnersDesk.windows)
    for point in [OwnersDesk.hiddenAmp.frame.center, Point(x: 300, y: 500), Point(x: 1800, y: 1000)] {
      #expect(index.stack(at: point, windowsOnly: false) == [OwnersDesk.rex], "at \(point)")
      #expect(index.stack(at: point, windowsOnly: true) == [OwnersDesk.rex], "at \(point)")
    }
  }

  /// A front window over a larger back window, both read by Accessibility, and a Vision rectangle in both.
  private static let front = Candidate(id: 1, frame: Rect(x: 0, y: 0, width: 800, height: 600), source: .window, name: "Front")
  private static let back = Candidate(id: 2, frame: Rect(x: 100, y: 100, width: 1000, height: 700), source: .window, name: "Back")
  private static let frontButton = Candidate(id: 1_010_000, frame: Rect(x: 300, y: 300, width: 100, height: 40), source: .element, name: "Front button")
  private static let backButton = Candidate(id: 1_020_000, frame: Rect(x: 310, y: 290, width: 60, height: 30), source: .element, name: "Back button")
  private static let backPane = Candidate(id: 1_020_001, frame: Rect(x: 700, y: 400, width: 300, height: 300), source: .element, name: "Back pane")
  private static let shape = Candidate(id: 500_000, frame: Rect(x: 320, y: 305, width: 40, height: 30), source: .vision, name: "Rectangle")

  private static func desk(frontElements: [Candidate]) -> CandidateIndex {
    var index = CandidateIndex([front, back, shape])
    index.mergeElements([backButton, backPane], of: back.id)
    index.mergeElements(frontElements, of: front.id)
    return index
  }

  @Test func elementsOfAWindowBehindNeverHoverOrOutline() {
    let index = Self.desk(frontElements: [Self.frontButton])
    let point = Point(x: 320, y: 310)
    #expect(index.stack(at: point, windowsOnly: false).map(\.name) == ["Front button", "Front"])
    #expect(index.stack(at: point, windowsOnly: true) == [Self.front])
    #expect(index.breadcrumb(for: Self.frontButton).map(\.name) == ["Front", "Front button"])
    #expect(index.neighbors(of: Self.frontButton) == [Self.front.frame], "no faint outline of the back window's elements")
    #expect(index.stack(at: Point(x: 900, y: 650), windowsOnly: false).map(\.name) == ["Back pane", "Back"])
  }

  @Test func visionRectanglesHoverOnlyInAWindowWhoseAccessibilityReadCameBackEmpty() {
    let point = Point(x: 330, y: 310)
    var unread = CandidateIndex([Self.front, Self.shape])
    #expect(unread.stack(at: point, windowsOnly: false) == [Self.front], "no Vision before the read finishes")
    unread.mergeElements([], of: Self.front.id)
    #expect(unread.stack(at: point, windowsOnly: false) == [Self.shape, Self.front])
    #expect(unread.breadcrumb(for: Self.shape) == [Self.front, Self.shape])
    let read = Self.desk(frontElements: [Self.frontButton])
    #expect(read.stack(at: point, windowsOnly: false).map(\.name) == ["Front button", "Front"], "never Vision on top of Accessibility")
  }

  @Test func dragEdgesSnapOnlyToWhatCanBeSeen() {
    var index = CandidateIndex(OwnersDesk.windows)
    #expect(!index.visible.contains(OwnersDesk.hiddenAmp))
    #expect(index.visible.contains(OwnersDesk.rex))
    index = Self.desk(frontElements: [Self.frontButton])
    #expect(Set(index.visible.map(\.name)) == ["Front", "Back", "Front button", "Back button", "Back pane"])
  }

  @Test func aLateReadNeverMovesTheOutlineUnderAStillCursor() {
    let display = OverlayDisplay(id: 1, bounds: Rect(x: 0, y: 0, width: 1920, height: 1080), grid: PixelGrid(scale: 2))
    let cursor = DisplayPoint(display: 1, point: Point(x: 320, y: 310))
    var machine = OverlayMachine(padding: 16, snapping: true)
    machine.send(.open(.area, displays: [display], cursor: cursor))
    machine.send(.candidatesArrived([Self.front, Self.back, Self.shape], display: 1))
    #expect(Self.outlined(machine) == Self.front)
    machine.send(.elementsArrived([Self.frontButton], window: Self.front.id, display: 1))
    #expect(Self.outlined(machine) == Self.front)
    machine.send(.elementsArrived([Self.backButton], window: Self.back.id, display: 1))
    #expect(Self.outlined(machine) == Self.front)
    machine.send(.mouseMoved(DisplayPoint(display: 1, point: Point(x: 321, y: 310))))
    #expect(Self.outlined(machine)?.name == Self.frontButton.name)
  }

  private static func outlined(_ machine: OverlayMachine) -> Candidate? {
    guard case .choosing(let hover) = machine.phase else { return nil }
    return hover.pick.current
  }
}
