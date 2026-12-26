import ShowAndAskCore
import Testing

struct Markers {
  private func shot(withMarkers count: Int) -> Shot {
    var shot = Shot(displayID: 1, scale: 2, selection: Rect(x: 0, y: 0, width: 400, height: 300))
    for index in 0..<count {
      shot = MarkerNumbering.addMarker(to: shot, at: Point(x: Double(index) * 20, y: 10), color: .red).shot
      shot.prompt += "note \(index + 1)"
    }
    return shot
  }

  @Test func threeMarkersGiveThreeLines() {
    var shot = Shot(displayID: 1, scale: 2, selection: Rect(x: 0, y: 0, width: 400, height: 300))
    let first = MarkerNumbering.addMarker(to: shot, at: Point(x: 10, y: 10), color: .red)
    #expect(first.shot.prompt == "1. ")
    #expect(first.cursor == 3)
    shot = first.shot
    shot.prompt += "the button"
    let second = MarkerNumbering.addMarker(to: shot, at: Point(x: 30, y: 10), color: .blue)
    #expect(second.shot.prompt == "1. the button\n2. ")
    #expect(second.cursor == second.shot.prompt.utf16.count)
    shot = second.shot
    shot.prompt += "the label\n"
    let third = MarkerNumbering.addMarker(to: shot, at: Point(x: 50, y: 10), color: .green)
    #expect(third.shot.prompt == "1. the button\n2. the label\n3. ")
    #expect(third.shot.markerNumbers == [1, 2, 3])
    #expect(PromptComposer.lines(of: third.shot.prompt).map(\.marker) == [1, 2, 3])
  }

  @Test func deletingMarkerTwoRenumbersTheRest() throws {
    let shot = shot(withMarkers: 3)
    #expect(shot.prompt == "1. note 1\n2. note 2\n3. note 3")
    let markerTwo = try #require(shot.annotations.first(where: { $0.markerNumber == 2 }))
    let after = MarkerNumbering.remove(markerTwo.id, from: shot)
    #expect(after.markerNumbers == [1, 2])
    #expect(after.prompt == "1. note 1\n2. note 3")
    let movedMarker = try #require(after.annotations.first(where: { $0.markerNumber == 2 }))
    #expect(movedMarker.shape == .marker(center: Point(x: 40, y: 10), number: 2))
  }

  @Test func numbersKeepCountingPastNine() throws {
    let shot = shot(withMarkers: 12)
    #expect(shot.markerNumbers == Array(1...12))
    let lines = PromptComposer.lines(of: shot.prompt)
    #expect(lines.map(\.marker) == Array(1...12).map(Optional.some))
    #expect(lines[10] == PromptLine(marker: 11, text: "note 11"))
    let markerTen = try #require(shot.annotations.first(where: { $0.markerNumber == 10 }))
    let after = MarkerNumbering.remove(markerTen.id, from: shot)
    #expect(after.markerNumbers == Array(1...11))
    #expect(PromptComposer.lines(of: after.prompt)[9] == PromptLine(marker: 10, text: "note 11"))
    #expect(MarkerNumbering.addMarker(to: after, at: .zero, color: .red).shot.prompt.hasSuffix("\n12. "))
  }

  @Test func deletingAMarkerWhoseLineWasEditedAwayKeepsOtherText() throws {
    var shot = shot(withMarkers: 2)
    shot.prompt = "intro\n2. note 2"
    let markerOne = try #require(shot.annotations.first(where: { $0.markerNumber == 1 }))
    #expect(MarkerNumbering.remove(markerOne.id, from: shot).prompt == "intro\n1. note 2")
  }
}
