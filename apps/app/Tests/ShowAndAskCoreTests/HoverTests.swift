import Foundation
import ShowAndAskCore
import Testing

enum HoverFixture {
  static let window = Candidate(
    id: 1, frame: Rect(x: 100, y: 100, width: 800, height: 600), source: .window, name: "Browser window")
  static let page = Candidate(
    id: 2, frame: Rect(x: 100, y: 140, width: 800, height: 560), source: .element, name: "Page", parentID: 1)
  static let card = Candidate(
    id: 3, frame: Rect(x: 200, y: 200, width: 300, height: 200), source: .element, name: "Checkout card", parentID: 2)
  static let button = Candidate(
    id: 4, frame: Rect(x: 220, y: 340, width: 120, height: 40), source: .element, name: "Pay", parentID: 3)
  static let icon = Candidate(
    id: 5, frame: Rect(x: 225, y: 350, width: 16, height: 16), source: .element, name: "Lock icon", parentID: 4)
  static let banner = Candidate(
    id: 6, frame: Rect(x: 300, y: 330, width: 180, height: 60), source: .element, name: "Promo banner", parentID: 3)

  static let all = [window, page, card, button, icon, banner]
  static let index = CandidateIndex(all)
}

@Suite struct Hover {
  @Test func picksTheSmallestCandidateAtLeast24pt() {
    let stack = HoverFixture.index.stack(at: Point(x: 230, y: 355), windowsOnly: false)
    #expect(stack.map(\.name) == ["Pay", "Checkout card", "Page", "Browser window"])
    #expect(HoverPick(stack: stack).current == HoverFixture.button)
  }

  @Test func upGoesToTheParentAndDownBack() {
    var pick = HoverPick(stack: HoverFixture.index.stack(at: Point(x: 230, y: 355), windowsOnly: false))
    pick.parent()
    #expect(pick.current == HoverFixture.card)
    pick.parent()
    #expect(pick.current == HoverFixture.page)
    pick.parent()
    pick.parent()
    #expect(pick.current == HoverFixture.window)
    pick.child()
    pick.child()
    pick.child()
    pick.child()
    #expect(pick.current == HoverFixture.button)
  }

  @Test func tabCyclesOverlappingCandidates() {
    var pick = HoverPick(stack: HoverFixture.index.stack(at: Point(x: 320, y: 370), windowsOnly: false))
    #expect(pick.current == HoverFixture.button)
    pick.cycle()
    #expect(pick.current == HoverFixture.banner)
    pick.cycle()
    #expect(pick.current == HoverFixture.button)

    var nested = HoverPick(stack: HoverFixture.index.stack(at: Point(x: 250, y: 250), windowsOnly: false))
    #expect(nested.current == HoverFixture.card)
    nested.cycle()
    #expect(nested.current == HoverFixture.page)
    nested.cycle()
    nested.cycle()
    #expect(nested.current == HoverFixture.card)
  }

  @Test func windowModePicksOnlyWindows() {
    let stack = HoverFixture.index.stack(at: Point(x: 230, y: 355), windowsOnly: true)
    #expect(stack == [HoverFixture.window])
    #expect(HoverFixture.index.stack(at: Point(x: 10, y: 10), windowsOnly: true).isEmpty)
  }

  @Test func theBreadcrumbRunsFromTheWindowDown() {
    let index = HoverFixture.index
    #expect(index.breadcrumb(for: HoverFixture.button).map(\.name) == ["Browser window", "Page", "Checkout card", "Pay"])
    #expect(index.breadcrumb(for: HoverFixture.banner).map(\.name) == ["Browser window", "Page", "Checkout card", "Promo banner"])
    #expect(index.breadcrumb(for: HoverFixture.window) == [HoverFixture.window])
  }

  @Test func mergedCandidatesJoinTheStack() {
    var index = CandidateIndex([HoverFixture.window])
    index.merge([HoverFixture.card])
    #expect(index.stack(at: Point(x: 250, y: 250), windowsOnly: false) == [HoverFixture.card, HoverFixture.window])
    #expect(index.breadcrumb(for: HoverFixture.card).first == HoverFixture.window)
  }

  @Test func twoThousandCandidatesHitTestUnderOneMillisecond() {
    var candidates: [Candidate] = []
    for id in 0..<2_000 {
      let column = Double(id % 50), row = Double(id / 50)
      let frame = Rect(x: column * 30, y: row * 25, width: 28 + Double(id % 7) * 20, height: 24 + Double(id % 5) * 15)
      candidates.append(Candidate(id: id, frame: frame, source: id % 40 == 0 ? .window : .element, name: "c\(id)"))
    }
    let index = CandidateIndex(candidates)
    let clock = ContinuousClock()
    var hits = 0
    let runs = (0..<9).map { run in
      clock.measure {
        hits += index.stack(at: Point(x: 700 + Double(run), y: 500), windowsOnly: false).count
      }
    }
    #expect(hits > 0)
    let median = runs.sorted()[runs.count / 2]
    #expect(median < .milliseconds(1), "median hit test took \(median)")
  }
}
