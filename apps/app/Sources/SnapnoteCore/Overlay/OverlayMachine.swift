import Foundation

/// How a capture starts. Section 9.
public enum CaptureMode: Hashable, Sendable {
  case area, window, fullScreen
}

/// One display the overlay covers, in its own local points.
public struct OverlayDisplay: Hashable, Sendable {
  public var id: UInt32
  public var bounds: Rect
  public var grid: PixelGrid

  public init(id: UInt32, bounds: Rect, grid: PixelGrid) {
    self.id = id
    self.bounds = bounds
    self.grid = grid
  }
}

/// A point on one display, in that display's local points.
public struct DisplayPoint: Hashable, Sendable {
  public var display: UInt32
  public var point: Point

  public init(display: UInt32, point: Point) {
    self.display = display
    self.point = point
  }
}

/// The hover phase: the cursor, window mode and the outlined candidate. CAP-4, CAP-5, CAP-7.
public struct Hover: Hashable, Sendable {
  public var display: UInt32
  public var cursor: Point
  public var windowMode: Bool
  public var pick: HoverPick
  /// ⌥ is held, so a click takes the candidate with no padding. CAP-6.
  public var tight = false
}

/// The drag phase. `anchor` is the fixed corner, `pointer` the raw cursor and `press` where the
/// button went down. SEL-1 to SEL-3.
public struct Drag: Hashable, Sendable {
  public var display: UInt32
  /// The candidate under the press, which a click takes; a click on nothing goes back to hovering.
  public var hovered: Candidate?
  public var windowMode: Bool
  public var press: Point
  public var anchor: Point
  public var pointer: Point
  public var result: DragResult
}

/// Where the overlay is in one capture. Section 7.
public enum OverlayPhase: Hashable, Sendable {
  case closed
  case choosing(Hover)
  case dragging(Drag)
  case annotating(Shot)
}

/// Everything the person or the system does to the overlay.
public enum OverlayEvent: Hashable, Sendable {
  /// A capture hotkey. While open, only full screen counts. Section 11.
  case open(CaptureMode, displays: [OverlayDisplay], cursor: DisplayPoint)
  /// Opens a copied shot again for editing. OUT-3.
  case reopen(Shot, display: OverlayDisplay)
  /// Candidates found after the overlay opened, merged into that display's index. Ids must be new.
  case candidatesArrived([Candidate], display: UInt32)
  /// The finished Accessibility read of one window, or of the bare display when `window` is nil,
  /// even when it found nothing. Ids must be new. CAP-3.
  case elementsArrived([Candidate], window: Int?, display: UInt32)
  case mouseMoved(DisplayPoint)
  case toggleWindowMode
  case parent, child, cycle
  /// ⌥ went down or up while hovering: the outline shows the tight crop. CAP-6.
  case tightChanged(Bool)
  case mouseDown(DisplayPoint)
  /// A drag step in the dragging display's points. `moving` is Space held: the whole selection moves.
  case mouseDragged(Point, DragModifiers, moving: Bool)
  /// The end of a press. `tight` is ⌥ held: a click takes the candidate with no padding.
  case mouseUp(Point, tight: Bool)
  /// ⏎: take the outlined candidate.
  case take(tight: Bool)
  case cancel
  case copy(Shot)
}

/// What the shell must do after an event, beyond redrawing the phase.
public enum OverlayEffect: Hashable, Sendable {
  /// Show the annotate view for this shot on its display.
  case annotate(Shot)
  /// Write this shot to the clipboard, then close every panel. OUT-1.
  case copy(Shot)
  /// Close every panel and write nothing. OUT-5.
  case close
}

/// The capture overlay's state machine: closed → choosing → dragging → annotating → closed.
/// Pure: the shell feeds it events and draws `phase`. Section 7, CAP-4 to CAP-10, SEL-1 to SEL-5, OUT-5.
public struct OverlayMachine: Sendable {
  public private(set) var phase = OverlayPhase.closed
  public private(set) var displays: [OverlayDisplay] = []
  public private(set) var indexes: [UInt32: CandidateIndex] = [:]
  /// The crop padding of a click, in points. CAP-6.
  public var padding: Double
  /// Whether drag edges snap. SEL-1.
  public var snapping: Bool

  public init(padding: Double, snapping: Bool) {
    self.padding = padding
    self.snapping = snapping
  }

  public var isOpen: Bool { phase != .closed }

  public func display(_ id: UInt32) -> OverlayDisplay? {
    displays.first { $0.id == id }
  }

  @discardableResult
  public mutating func send(_ event: OverlayEvent) -> OverlayEffect? {
    switch event {
    case .open(let mode, let displays, let cursor):
      return open(mode, displays: displays, cursor: cursor)
    case .reopen(let shot, let display):
      guard phase == .closed else { return nil }
      displays = [display]
      return annotate(shot)
    case .candidatesArrived(let found, let display):
      merge(on: display) { $0.merge(found) }
      return nil
    case .elementsArrived(let found, let window, let display):
      merge(on: display) { $0.mergeElements(found, of: window) }
      return nil
    case .cancel:
      guard isOpen else { return nil }
      close()
      return .close
    case .copy(let shot):
      guard case .annotating = phase else { return nil }
      close()
      return .copy(shot)
    default:
      break
    }
    switch phase {
    case .closed, .annotating: return nil
    case .choosing(let hover): return choosing(hover, event)
    case .dragging(let drag): return dragging(drag, event)
    }
  }

  private mutating func open(_ mode: CaptureMode, displays newDisplays: [OverlayDisplay], cursor: DisplayPoint) -> OverlayEffect? {
    if isOpen {
      guard mode == .fullScreen, let display = display(cursor.display) ?? displays.first else { return nil }
      return annotate(Shot(displayID: display.id, scale: display.grid.scale, selection: display.bounds))
    }
    displays = newDisplays
    indexes = Dictionary(uniqueKeysWithValues: newDisplays.map { ($0.id, CandidateIndex([])) })
    guard let display = display(cursor.display) ?? displays.first else { return nil }
    if mode == .fullScreen {
      return annotate(Shot(displayID: display.id, scale: display.grid.scale, selection: display.bounds))
    }
    let windowMode = mode == .window
    phase = .choosing(Hover(display: display.id, cursor: cursor.point, windowMode: windowMode,
                            pick: pick(at: cursor.point, on: display.id, windowMode: windowMode)))
    return nil
  }

  private mutating func choosing(_ hover: Hover, _ event: OverlayEvent) -> OverlayEffect? {
    var hover = hover
    switch event {
    case .mouseMoved(let at):
      guard display(at.display) != nil else { return nil }
      hover.display = at.display
      hover.cursor = at.point
      hover.pick = pick(at: at.point, on: at.display, windowMode: hover.windowMode)
    case .toggleWindowMode:
      hover.windowMode.toggle()
      hover.pick = pick(at: hover.cursor, on: hover.display, windowMode: hover.windowMode)
    case .tightChanged(let tight): hover.tight = tight
    case .parent: hover.pick.parent()
    case .child: hover.pick.child()
    case .cycle: hover.pick.cycle()
    case .mouseDown(let at):
      let hovered = at.display == hover.display ? hover.pick.current : nil
      return startDrawing(at, hovered: hovered, windowMode: hover.windowMode)
    case .take(let tight):
      guard let candidate = hover.pick.current, let display = display(hover.display) else { return nil }
      return take(candidate, tight: tight, on: display)
    default:
      return nil
    }
    phase = .choosing(hover)
    return nil
  }

  private mutating func dragging(_ drag: Drag, _ event: OverlayEvent) -> OverlayEffect? {
    guard let display = display(drag.display) else { return nil }
    var drag = drag
    switch event {
    case .mouseDragged(let point, let modifiers, let moving):
      if moving {
        drag.anchor = Point(x: drag.anchor.x + point.x - drag.pointer.x, y: drag.anchor.y + point.y - drag.pointer.y)
      }
      drag.pointer = point
      drag.result = SnapEngine.drag(
        from: drag.anchor, to: point, modifiers: modifiers, candidates: indexes[display.id]?.visible ?? [],
        display: display.bounds, grid: display.grid, snapping: snapping)
      phase = .dragging(drag)
      return nil
    case .mouseUp(let point, let tight):
      let rect = drag.result.rect
      guard SnapEngine.isClick(from: drag.press, to: point) || SnapEngine.isTooThin(rect) else {
        return annotate(Shot(displayID: display.id, scale: display.grid.scale, selection: rect))
      }
      return click(drag, at: point, tight: tight, on: display)
    default:
      return nil
    }
  }

  private mutating func click(_ drag: Drag, at point: Point, tight: Bool, on display: OverlayDisplay) -> OverlayEffect? {
    if let hovered = drag.hovered { return take(hovered, tight: tight, on: display) }
    phase = .choosing(Hover(display: display.id, cursor: point, windowMode: drag.windowMode,
                            pick: pick(at: point, on: display.id, windowMode: drag.windowMode)))
    return nil
  }

  private mutating func startDrawing(_ at: DisplayPoint, hovered: Candidate?, windowMode: Bool) -> OverlayEffect? {
    guard display(at.display) != nil else { return nil }
    let result = DragResult(rect: Rect(origin: at.point, size: Size(width: 0, height: 0)), guides: [], equalPadding: false)
    phase = .dragging(Drag(display: at.display, hovered: hovered, windowMode: windowMode,
                           press: at.point, anchor: at.point, pointer: at.point, result: result))
    return nil
  }

  private mutating func take(_ candidate: Candidate, tight: Bool, on display: OverlayDisplay) -> OverlayEffect {
    let crop = Crop.padded(candidate.frame, padding: tight ? 0 : padding, display: display.bounds)
    return annotate(Shot(displayID: display.id, scale: display.grid.scale, selection: display.grid.round(crop)))
  }

  private mutating func annotate(_ shot: Shot) -> OverlayEffect {
    phase = .annotating(shot)
    return .annotate(shot)
  }

  private mutating func merge(on display: UInt32, _ change: (inout CandidateIndex) -> Void) {
    guard isOpen, indexes[display] != nil else { return }
    change(&indexes[display]!)
    if case .choosing(var hover) = phase, hover.display == display {
      let outlined = hover.pick.current
      hover.pick = pick(at: hover.cursor, on: display, windowMode: hover.windowMode)
      hover.pick.select(outlined)
      phase = .choosing(hover)
    }
  }

  private mutating func close() {
    phase = .closed
    displays = []
    indexes = [:]
  }

  private func pick(at point: Point, on display: UInt32, windowMode: Bool) -> HoverPick {
    HoverPick(stack: indexes[display]?.stack(at: point, windowsOnly: windowMode) ?? [])
  }
}
