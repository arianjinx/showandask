import CoreGraphics
import ShowAndAskCore
import ShowAndAskMac
import Testing

@Suite struct ElementTree {
  private let display = DisplayInfo(id: 1, quartzFrame: CGRect(x: 0, y: 0, width: 1512, height: 982), scale: 2)

  private func node(_ frame: CGRect?, parent: Int?, role: String = "AXGroup", description: String = "group", title: String = "") -> ElementNode {
    ElementNode(ElementAttributes(role: role, roleDescription: description, title: title, frame: frame), parent: parent)
  }

  @Test func elementsBecomeCandidatesLinkedToTheirParents() {
    let nodes = [
      node(CGRect(x: 100, y: 100, width: 800, height: 600), parent: nil, role: "AXWindow"),
      node(CGRect(x: 100, y: 140, width: 200, height: 560), parent: 0, description: "sidebar"),
      node(CGRect(x: 110, y: 150, width: 180, height: 30), parent: 1, role: "AXButton", description: "button", title: "Save"),
      node(CGRect(x: 300, y: 140, width: 600, height: 560), parent: 0, description: "content"),
    ]
    let candidates = ElementCandidates.candidates(from: nodes, display: display, firstID: 50)
    #expect(candidates.map(\.id) == [50, 51, 52])
    #expect(candidates.map(\.parentID) == [nil, 50, nil])
    #expect(candidates.map(\.name) == ["sidebar", "button “Save”", "content"])
    #expect(candidates[1].frame == Rect(x: 110, y: 150, width: 180, height: 30))
    #expect(candidates.allSatisfy { $0.source == .element })
  }

  @Test func framelessAndSameSizeWrappersAreSkippedButTheirChildrenKept() {
    let nodes = [
      node(CGRect(x: 0, y: 0, width: 800, height: 600), parent: nil, role: "AXWindow"),
      node(CGRect(x: 0, y: 0, width: 800, height: 600), parent: 0),
      node(nil, parent: 1),
      node(CGRect(x: 10, y: 10, width: 100, height: 100), parent: 2, description: "card"),
    ]
    let candidates = ElementCandidates.candidates(from: nodes, display: display, firstID: 0)
    #expect(candidates.map(\.name) == ["card"])
    #expect(candidates.first?.parentID == nil)
  }

  @Test func elementsOutsideTheWindowAreDroppedWithTheirChildren() {
    let nodes = [
      node(CGRect(x: 0, y: 0, width: 800, height: 600), parent: nil, role: "AXWindow"),
      node(CGRect(x: 0, y: 2000, width: 800, height: 600), parent: 0, description: "scrolled away"),
      node(CGRect(x: 0, y: 2010, width: 10, height: 10), parent: 1),
      node(CGRect(x: 700, y: 500, width: 300, height: 300), parent: 0, description: "overflow"),
    ]
    let candidates = ElementCandidates.candidates(from: nodes, display: display, firstID: 0)
    #expect(candidates.map(\.name) == ["overflow"])
    #expect(candidates.first?.frame == Rect(x: 700, y: 500, width: 100, height: 100))
  }

  @Test func framesBecomeLocalToASecondDisplay() {
    let right = DisplayInfo(id: 2, quartzFrame: CGRect(x: 1512, y: -100, width: 1920, height: 1080), scale: 1)
    let nodes = [
      node(CGRect(x: 1600, y: 0, width: 800, height: 600), parent: nil, role: "AXWindow"),
      node(CGRect(x: 1700, y: 50, width: 100, height: 40), parent: 0, description: "field"),
    ]
    #expect(ElementCandidates.candidates(from: nodes, display: right, firstID: 0).map(\.frame) == [Rect(x: 188, y: 150, width: 100, height: 40)])
  }

  @Test func longTitlesAreShortened() {
    let title = String(repeating: "a", count: 60)
    let name = ElementAttributes(role: "AXButton", roleDescription: "button", title: title).displayName
    #expect(name == "button “\(String(repeating: "a", count: ElementCandidates.maximumTitleLength))…”")
    #expect(ElementAttributes(role: "AXUnknown").displayName == "AXUnknown")
  }
}

@Suite struct ElementWalkLimits {
  private struct Fake {
    let depth: Int
    let path: [Int]
  }

  private func children(of element: Fake, fanOut: Int) -> [Fake] {
    (0..<fanOut).map { Fake(depth: element.depth + 1, path: element.path + [$0]) }
  }

  @Test func stopsAtTheDepthLimit() {
    var limits = ElementCandidates.Limits()
    limits.depth = 3
    let nodes = ElementCandidates.walk(from: Fake(depth: 0, path: []), limits: limits) { element in
      (ElementAttributes(title: "\(element.depth)"), children(of: element, fanOut: 1))
    }
    #expect(nodes.count == 4)
    #expect(nodes.map(\.parent) == [nil, 0, 1, 2])
  }

  @Test func stopsAtTheCountLimitBreadthFirst() {
    var limits = ElementCandidates.Limits()
    limits.count = 5
    let nodes = ElementCandidates.walk(from: Fake(depth: 0, path: []), limits: limits) { element in
      (ElementAttributes(title: "\(element.depth)"), children(of: element, fanOut: 3))
    }
    #expect(nodes.map(\.attributes.title) == ["0", "1", "1", "1", "2"])
    #expect(nodes.map(\.parent) == [nil, 0, 0, 0, 1])
  }

  @Test func aTargetThatStopsAnsweringEndsTheWalkWithWhatWasRead() {
    var reads = 0
    let nodes = ElementCandidates.walk(from: Fake(depth: 0, path: []), limits: ElementCandidates.Limits()) { element in
      reads += 1
      return reads > 3 ? nil : (ElementAttributes(), children(of: element, fanOut: 2))
    }
    #expect(nodes.count == 3)
  }

  @Test func defaultsMatchTheSpec() {
    let limits = ElementCandidates.Limits()
    #expect(limits.depth == 12)
    #expect(limits.count == 2000)
    #expect(limits.perCallTimeout == 0.05)
  }
}
