import AppKit
import ShowAndAskCore
import Testing

@testable import ShowAndAsk

@MainActor
@Suite struct AnnotateKeyMap {
  @Test func escCancelsFromEitherFocus() {
    for focused in [true, false] {
      #expect(AnnotateKeys.action(for: KeyPress(.escape), promptFocused: focused) == .cancel)
    }
  }

  @Test func deleteRemovesOnlyFromTheCanvas() {
    #expect(AnnotateKeys.action(for: KeyPress(.delete), promptFocused: false) == .deleteSelection)
    #expect(AnnotateKeys.action(for: KeyPress(.delete), promptFocused: true) == .passThrough)
  }

  @Test func commandZUndoesAndShiftCommandZRedoesInEitherFocus() {
    for focused in [true, false] {
      #expect(AnnotateKeys.action(for: KeyPress(.character("z"), modifiers: .command), promptFocused: focused) == .undo)
      #expect(AnnotateKeys.action(for: KeyPress(.character("z"), modifiers: [.command, .shift]), promptFocused: focused) == .redo)
    }
  }

  @Test func eachToolKeyPicksItsToolOnTheCanvas() {
    for tool in Tool.allCases {
      let press = KeyPress(.character(Character(tool.rawValue)))
      #expect(AnnotateKeys.action(for: press, promptFocused: false) == .pickTool(tool))
      #expect(AnnotateKeys.action(for: press, promptFocused: true) == .passThrough)
    }
  }
}

@MainActor
@Suite struct AnnotateNudge {
  @Test func arrowsMoveTheSelectionsBottomRightEdgesAndShiftMovesTen() throws {
    let view = try AnnotateFixture.view()
    AnnotateFixture.press(.arrow(.right), into: view)
    #expect(view.shot.selection == Rect(x: 5, y: 5, width: 21, height: 10))
    AnnotateFixture.press(.arrow(.bottom), modifiers: .shift, into: view)
    #expect(view.shot.selection == Rect(x: 5, y: 5, width: 21, height: 20))
    view.handle(KeyPress(.character("z"), modifiers: .command))
    #expect(view.shot.selection == Rect(x: 5, y: 5, width: 21, height: 10))
  }

  @Test func arrowsTypeInThePrompt() {
    #expect(AnnotateKeys.action(for: KeyPress(.arrow(.left)), promptFocused: true) == .passThrough)
    #expect(AnnotateKeys.action(for: KeyPress(.arrow(.left)), promptFocused: false) == .nudge(toward: .left, big: false))
  }
}

@MainActor
@Suite struct AnnotateFocusFlow {
  @Test func tabMovesFocusBetweenPromptAndCanvas() throws {
    let view = try AnnotateFixture.view()
    #expect(view.focus == .canvas)
    AnnotateFixture.press(.tab, into: view)
    #expect(view.focus == .prompt)
    AnnotateFixture.press(.tab, into: view)
    #expect(view.focus == .canvas)
  }

  @Test func escCancelsWhileTyping() throws {
    let view = try AnnotateFixture.view()
    var cancels = 0
    view.onCancel = { cancels += 1 }
    view.setFocus(.prompt)
    AnnotateFixture.type("ab", into: view)
    AnnotateFixture.press(.escape, into: view)
    #expect(cancels == 1)
  }
}

@MainActor
@Suite struct AnnotateShapes {
  @Test func aClickNearAnArrowSelectsIt() {
    let arrow = Annotation(id: 7, shape: .arrow(from: Point(x: 0, y: 0), to: Point(x: 100, y: 0)), color: .red)
    let size: (String) -> Size = { _ in Size(width: 10, height: 10) }
    #expect(AnnotationGeometry.hit(Point(x: 50, y: 4), in: [arrow], textSize: size) == 7)
    #expect(AnnotationGeometry.hit(Point(x: 50, y: 20), in: [arrow], textSize: size) == nil)
  }

  @Test func theTopmostAnnotationWinsAHit() {
    let rect = Rect(x: 0, y: 0, width: 50, height: 50)
    let below = Annotation(id: 1, shape: .highlight(rect), color: .red)
    let above = Annotation(id: 2, shape: .redact(rect), color: .red)
    let size: (String) -> Size = { _ in Size(width: 10, height: 10) }
    #expect(AnnotationGeometry.hit(Point(x: 10, y: 10), in: [below, above], textSize: size) == 2)
    #expect(AnnotationGeometry.hit(Point(x: 300, y: 300), in: [below, above], textSize: size) == nil)
  }

  @Test func draggingACornerKeepsTheOppositeCorner() {
    let box = AnnotationShape.box(Rect(x: 10, y: 10, width: 20, height: 20))
    let resized = AnnotationGeometry.resized(box, dragging: .corner(horizontal: .right, vertical: .bottom), to: Point(x: 50, y: 40))
    #expect(resized == .box(Rect(x: 10, y: 10, width: 40, height: 30)))
  }

  @Test func cornersShowDiagonalResizeCursorsAndSidesStraightOnes() {
    let positions: [NSCursor.FrameResizePosition] = [.topLeft, .top, .topRight, .right, .bottomRight, .bottom, .bottomLeft, .left]
    #expect(SelectionHandle.all.map(\.framePosition) == positions)
  }

  @Test func selectionHandlesStayOnTheDisplayAndAboveTheMinimum() {
    let display = Rect(x: 0, y: 0, width: 100, height: 100)
    let selection = Rect(x: 20, y: 20, width: 40, height: 40)
    let topLeft = SelectionHandle(edges: [.left, .top])
    #expect(topLeft.resize(selection, to: Point(x: -30, y: -30), in: display, minimum: 8) == Rect(x: 0, y: 0, width: 60, height: 60))
    #expect(topLeft.resize(selection, to: Point(x: 90, y: 90), in: display, minimum: 8) == Rect(x: 52, y: 52, width: 8, height: 8))
  }
}

@MainActor
@Suite struct AnnotateSizeLabel {
  @Test func readsPointsAndScale() {
    #expect(SizeLabel.text(for: Rect(x: 3, y: 4, width: 520, height: 360), scale: 2) == "520 × 360 · @2x")
    #expect(SizeLabel.text(for: Rect(x: 0, y: 0, width: 20.5, height: 10), scale: 1) == "20.5 × 10 · @1x")
  }

  @Test func sitsInsideTheBottomRightCornerClearOfTheResizeGrabs() {
    let display = Rect(x: 0, y: 0, width: 800, height: 600)
    let label = Size(width: 100, height: 20)
    let selection = Rect(x: 200, y: 100, width: 300, height: 200)
    let origin = SizeLabel.origin(size: label, selection: selection, toolbar: Rect(x: 200, y: 50, width: 300, height: 44),
      panel: Rect(x: 200, y: 308, width: 300, height: 52), display: display)
    let pill = Rect(origin: origin, size: label)
    #expect(pill.maxX == selection.maxX - SizeLabel.inset)
    #expect(pill.maxY == selection.maxY - SizeLabel.inset)
    #expect(SelectionHandle.at(Point(x: pill.minX + label.width / 2, y: pill.minY + label.height / 2), on: selection, reach: 8) == nil)
  }

  @Test func movesToAnotherCornerWhenTheChromeDocksInside() {
    let display = Rect(x: 0, y: 0, width: 800, height: 600)
    let label = Size(width: 100, height: 20)
    let selection = display
    let panel = Rect(x: 250, y: 528, width: 540, height: 60)
    let toolbar = Rect(x: 400, y: 476, width: 390, height: 44)
    let origin = SizeLabel.origin(size: label, selection: selection, toolbar: toolbar, panel: panel, display: display)
    let pill = Rect(origin: origin, size: label)
    #expect(pill.intersection(panel.outset(by: Docking.gap / 2)) == nil)
    #expect(pill.intersection(toolbar.outset(by: Docking.gap / 2)) == nil)
    #expect(selection.contains(pill))
  }

  @Test func staysOffThePanelWhenTheSelectionIsAtTheBottom() {
    let display = Rect(x: 0, y: 0, width: 800, height: 600)
    let label = Size(width: 100, height: 20)
    let selection = Rect(x: 200, y: 480, width: 110, height: 30)
    let panel = Rect(x: 200, y: 420, width: 300, height: 52)
    let toolbar = Rect(x: 200, y: 360, width: 300, height: 44)
    let origin = SizeLabel.origin(size: label, selection: selection, toolbar: toolbar, panel: panel, display: display)
    let pill = Rect(origin: origin, size: label)
    #expect(pill.intersection(panel.outset(by: Docking.gap / 2)) == nil)
    #expect(pill.intersection(toolbar.outset(by: Docking.gap / 2)) == nil)
  }
}

@MainActor
@Suite struct AnnotateUndo {
  @Test func undoingABoxKeepsTextTypedAfterIt() {
    let before = Shot(displayID: 1, scale: 2, selection: Rect(x: 0, y: 0, width: 50, height: 50), prompt: "")
    var current = before
    current.annotations = [Annotation(id: 1, shape: .box(Rect(x: 1, y: 1, width: 5, height: 5)), color: .red)]
    current.prompt = "make it bigger"
    let restored = UndoRestore.restoring(before, over: current)
    #expect(restored.annotations.isEmpty)
    #expect(restored.prompt == "make it bigger")
  }

  @Test func undoingAMarkerTakesItsLineBack() {
    let before = Shot(displayID: 1, scale: 2, selection: Rect(x: 0, y: 0, width: 50, height: 50), prompt: "")
    var current = before
    current.annotations = [Annotation(id: 1, shape: .marker(center: Point(x: 5, y: 5), number: 1), color: .red)]
    current.prompt = "1. fix"
    #expect(UndoRestore.restoring(before, over: current).prompt == "")
  }
}

@MainActor
@Suite struct AnnotatePromptPanel {
  @Test func growsWithTheTextUpToEightLinesThenScrolls() {
    let panel = PromptPanel()
    func height(lines: Int) -> Double {
      panel.text = Array(repeating: "line", count: lines).joined(separator: "\n")
      return panel.preferredHeight(width: 400)
    }
    let one = height(lines: 1), two = height(lines: 2), eight = height(lines: 8)
    #expect(two > one)
    #expect(eight > two)
    #expect(height(lines: 9) == eight)
    #expect(height(lines: 30) == eight)
  }

  @Test func placeholderShowsOnlyWhileThePromptIsEmpty() {
    let panel = PromptPanel()
    #expect(panel.showsPlaceholder)
    panel.text = "1. Make this bigger"
    #expect(!panel.showsPlaceholder)
    panel.textView.string = ""
    panel.textDidChange(Notification(name: NSText.didChangeNotification))
    #expect(panel.showsPlaceholder)
  }
}

@MainActor
@Suite struct AnnotateToolbarLook {
  private func all<V: NSView>(_ type: V.Type, in view: NSView) -> [V] {
    view.subviews.flatMap { (($0 as? V).map { [$0] } ?? []) + all(type, in: $0) }
  }

  @Test func showsFourSwatchesAndClickingOnePicksItsColor() {
    let toolbar = AnnotateToolbar()
    var picked: [MarkColor] = []
    toolbar.onPickColor = { picked.append($0) }
    let swatches = all(SwatchButton.self, in: toolbar)
    #expect(swatches.count == MarkColor.allCases.count)
    swatches[2].performClick(nil)
    #expect(picked == [.blue])
  }

  @Test func everyToolShowsItsKeyLetterAndOnlyTheActiveToolIsFilled() {
    let toolbar = AnnotateToolbar()
    toolbar.show(tool: .highlight, color: .red, canUndo: false, canRedo: false)
    let tools = all(ToolButton.self, in: toolbar)
    #expect(tools.count == Tool.allCases.count)
    #expect(tools.map(\.isActive) == Tool.allCases.map { $0 == .highlight })
    let letters = tools.flatMap { all(NSTextField.self, in: $0) }.map(\.stringValue)
    #expect(letters == Tool.allCases.map { String($0.key) })
  }
}
