import ApplicationServices
import CoreGraphics
import Foundation
import ShowAndAskCore

/// What one Accessibility element says about itself. `frame` is in global Quartz points.
public struct ElementAttributes: Hashable, Sendable {
  public var role: String
  public var roleDescription: String
  public var title: String
  public var frame: CGRect?

  public init(role: String = "", roleDescription: String = "", title: String = "", frame: CGRect? = nil) {
    self.role = role
    self.roleDescription = roleDescription
    self.title = title
    self.frame = frame
  }

  /// "button “Save”", the role description alone, or the raw role when nothing better exists.
  public var displayName: String {
    let title = title.count > ElementCandidates.maximumTitleLength
      ? String(title.prefix(ElementCandidates.maximumTitleLength)) + "…" : title
    switch (roleDescription.isEmpty, title.isEmpty) {
    case (false, false): return "\(roleDescription) “\(title)”"
    case (true, false): return title
    case (false, true): return roleDescription
    case (true, true): return role
    }
  }
}

/// One element of a walked window tree. `parent` indexes the same list; the window is index 0.
public struct ElementNode: Hashable, Sendable {
  public var attributes: ElementAttributes
  public var parent: Int?

  public init(_ attributes: ElementAttributes, parent: Int?) {
    self.attributes = attributes
    self.parent = parent
  }
}

/// Accessibility element frames of the window under a point, read off the main thread with limits. CAP-3, CAP-9.
public enum ElementCandidates {
  public struct Limits: Sendable {
    public var depth = 12
    public var count = 2000
    public var perCallTimeout = 0.05
    /// The whole walk stops here and keeps what it has read.
    public var totalTimeout = 0.5

    public init() {}
  }

  public static let maximumTitleLength = 40

  private static let queue = DispatchQueue(label: "me.arianpradana.showandask.accessibility", qos: .userInitiated)

  /// The elements of the frontmost window under `point` (global Quartz points) on `display`, ids from
  /// `firstID`, each linked to its parent. Sets AXManualAccessibility on Electron apps first. Returns []
  /// without Accessibility permission or when the target app does not answer in time.
  @concurrent public static func prefetch(at point: CGPoint, display: DisplayInfo, firstID: Int, limits: Limits = Limits()) async -> [Candidate] {
    guard AXIsProcessTrusted() else { return [] }
    let signpost = Signposts.begin(.axPrefetch)
    defer { Signposts.end(.axPrefetch, signpost) }
    let nodes = await withCheckedContinuation { continuation in
      queue.async { continuation.resume(returning: AccessibilityReader(limits: limits).windowTree(at: point)) }
    }
    return candidates(from: nodes, display: display, firstID: firstID)
  }

  /// Walks breadth first from `root`: the root at depth 0, children down to `limits.depth`, at most
  /// `limits.count` nodes. `read` returns nil when the target stops answering, which ends the walk.
  public static func walk<Element>(
    from root: Element, limits: Limits, read: (Element) -> (attributes: ElementAttributes, children: [Element])?
  ) -> [ElementNode] {
    var nodes: [ElementNode] = []
    var queue: [(element: Element, parent: Int?, depth: Int)] = [(root, nil, 0)]
    var next = 0
    while next < queue.count, nodes.count < limits.count {
      let (element, parent, depth) = queue[next]
      next += 1
      guard let (attributes, children) = read(element) else { break }
      let index = nodes.count
      nodes.append(ElementNode(attributes, parent: parent))
      if depth < limits.depth {
        queue += children.map { ($0, index, depth + 1) }
      }
    }
    return nodes
  }

  private enum Anchor {
    case hidden
    case under(id: Int?, frame: Rect)
  }

  /// Candidates from a walked window tree. The window itself (node 0) is not a candidate: it comes
  /// from the window list. Frames are cut to the window and the display; an element outside them is
  /// dropped with everything under it. An element with no frame, or the same frame as its parent,
  /// is skipped and its children link to the nearest kept ancestor.
  public static func candidates(from nodes: [ElementNode], display: DisplayInfo, firstID: Int) -> [Candidate] {
    guard let window = nodes.first else { return [] }
    let windowFrame = window.attributes.frame.flatMap(display.clippedLocal)
    guard let clip = windowFrame ?? (window.attributes.frame == nil ? display.localBounds : nil) else { return [] }
    var anchors: [Anchor] = [.under(id: nil, frame: clip)]
    var result: [Candidate] = []
    for node in nodes.dropFirst() {
      guard let parent = node.parent, anchors.indices.contains(parent), case let .under(parentID, parentFrame) = anchors[parent] else {
        anchors.append(.hidden)
        continue
      }
      guard let quartz = node.attributes.frame else {
        anchors.append(anchors[parent])
        continue
      }
      guard let frame = display.local(quartz).intersection(clip) else {
        anchors.append(.hidden)
        continue
      }
      if frame == parentFrame {
        anchors.append(anchors[parent])
        continue
      }
      let id = firstID + result.count
      result.append(Candidate(id: id, frame: frame, source: .element, name: node.attributes.displayName, parentID: parentID))
      anchors.append(.under(id: id, frame: frame))
    }
    return result
  }
}
