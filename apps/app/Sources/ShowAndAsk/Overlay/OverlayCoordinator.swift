import AppKit
import ShowAndAskCore
import ShowAndAskMac

/// Owns the overlay panels, one per display, created at launch and kept hidden. Runs one capture
/// from the hotkey to copy or cancel. CAP-1, CAP-2, section 7.
final class OverlayCoordinator {
  static let shared = OverlayCoordinator()

  /// Called after a copy, with the exported shot and the frozen display it came from.
  var onCopied: ((ExportedShot, FrozenDisplay) -> Void)?

  /// Called with true once the overlay shows, after the shot is taken, and with false once it has
  /// closed. A tinted menu bar icon drops out of a shot on macOS 27, so the tint waits for the shot.
  var onOpenChange: ((Bool) -> Void)?

  var isOpen: Bool { stage != .idle }

  private enum Stage: Equatable {
    case idle, capturing(CaptureMode), open, notice

    var isShown: Bool { self == .open || self == .notice }
  }

  /// Each candidate source numbers its ids from its own base, so merged ids never collide.
  /// Every Accessibility lookup gets its own block of `elementStride` ids.
  private enum FirstID {
    static let windows = 1
    static let vision = 500_000
    static let elements = 1_000_000
    static let elementStride = 10_000
  }

  private var stage = Stage.idle {
    didSet {
      if oldValue.isShown != stage.isShown { onOpenChange?(stage.isShown) }
    }
  }
  private var machine = OverlayMachine(padding: AppSettings().padding, snapping: AppSettings().edgeSnapping)
  private var panels: [CGDirectDisplayID: OverlayPanel] = [:]
  private var captureViews: [CGDirectDisplayID: CaptureView] = [:]
  private var frozen: [CGDirectDisplayID: FrozenDisplay] = [:]
  private var annotatingDisplay: CGDirectDisplayID?
  private let windows = WindowList()
  private var prefetches: [Task<Void, Never>] = []
  private var elementLookups = ElementLookups()
  private var session = 0
  /// Set when ⌃ was held with the capture key: this capture saves a PNG instead of copying. OUT-4.
  private var savesOnly = false
  private var observers: [NSObjectProtocol] = []

  /// Creates and hides the panels. Call once at launch.
  func prepare() {
    ScreenCapture.warmUp()
    buildPanels()
    refreshWindows()
    observers = [
      NotificationCenter.default.addObserver(
        forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
      ) { [weak self] _ in MainActor.assumeIsolated { self?.screensChanged() } },
      NSWorkspace.shared.notificationCenter.addObserver(
        forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
      ) { [weak self] _ in MainActor.assumeIsolated { self?.refreshWindows() } },
    ]
  }

  /// Starts a capture. A second hotkey while open is ignored, except full screen. Section 11.
  /// `saves` comes from ⌃ held with the capture key. OUT-4.
  func begin(_ mode: CaptureMode, saves: Bool = false) {
    switch stage {
    case .open:
      apply(.open(mode, displays: machine.displays, cursor: cursor(on: frozen.values.map(\.info))))
      return
    case .capturing:
      if mode == .fullScreen { stage = .capturing(.fullScreen) }
      return
    case .notice:
      closeAll()
    case .idle:
      break
    }
    let signpost = Signposts.begin(.hotkeyToOverlay)
    guard Permission.screenRecording.isGranted else {
      Signposts.end(.hotkeyToOverlay, signpost)
      showPermissionNotice()
      return
    }
    stage = .capturing(mode)
    savesOnly = saves
    session += 1
    let session = session
    let windows = windows
    Task {
      async let refreshed: Void = windows.refresh()
      let captured: Result<[FrozenDisplay], any Error>
      do { captured = .success(try await ScreenCapture.captureAll()) } catch { captured = .failure(error) }
      await refreshed
      present(captured, session: session)
      Signposts.end(.hotkeyToOverlay, signpost)
    }
  }

  /// Reopens a copied shot for editing, with its annotations and prompt as objects. OUT-3.
  func reopen(_ shot: Shot, frozen display: FrozenDisplay) {
    guard !isOpen, let panel = panels[display.info.id], let view = captureViews[display.info.id] else { return }
    session += 1
    stage = .open
    frozen = [display.info.id: display]
    view.prepare(frozen: display.image, scale: display.info.scale, elementsAvailable: true)
    panel.present(frozen: display.image, content: view, key: true)
    apply(.reopen(shot, display: Self.overlayDisplay(display)))
  }

  /// Opens the image on the clipboard for markup on the display under the cursor. Needs no
  /// permission, so it is what capture offers while Screen Recording is off.
  func markUpCopiedImage() {
    if stage == .notice { closeAll() }
    guard !isOpen, let image = CopiedImage.read() else { return }
    let displays = ScreenCapture.displays()
    let at = cursor(on: displays)
    guard let info = displays.first(where: { $0.id == at.display }),
      let (display, selection) = CopiedImage.frozen(image, on: info)
    else { return }
    reopen(Shot(displayID: info.id, scale: info.scale, selection: selection), frozen: display)
  }

  func cancel() {
    if machine.isOpen { apply(.cancel) } else { closeAll() }
  }

  private func present(_ captured: Result<[FrozenDisplay], any Error>, session: Int) {
    guard session == self.session, case .capturing(let mode) = stage else { return }
    let displays: [FrozenDisplay]
    switch captured {
    case .success(let found) where !found.isEmpty: displays = found
    case .failure(CaptureError.screenRecordingDenied): return showPermissionNotice()
    default: return closeAll()
    }
    frozen = Dictionary(displays.map { ($0.info.id, $0) }, uniquingKeysWith: { first, _ in first })
    let settings = SettingsStore.shared.settings
    machine.padding = settings.padding
    machine.snapping = settings.edgeSnapping
    stage = .open
    let cursor = cursor(on: displays.map(\.info))
    let effect = machine.send(.open(mode, displays: displays.map(Self.overlayDisplay), cursor: cursor,
                                      commandHeld: NSEvent.modifierFlags.contains(.command)))
    for display in displays {
      machine.send(.candidatesArrived(windows.candidates(on: display.info, firstID: FirstID.windows), display: display.info.id))
    }
    showPanels(displays, key: cursor.display)
    render()
    handle(effect)
    prefetch(around: cursor, session: session)
  }

  private func showPanels(_ displays: [FrozenDisplay], key: CGDirectDisplayID) {
    let elementsAvailable = Permission.accessibility.isGranted || !SettingsStore.shared.settings.offersElementSnapping
    let keyLast = displays.filter { $0.info.id != key } + displays.filter { $0.info.id == key }
    for display in keyLast {
      guard let panel = panels[display.info.id], let view = captureViews[display.info.id] else { continue }
      view.prepare(frozen: display.image, scale: display.info.scale, elementsAvailable: elementsAvailable)
      panel.present(frozen: display.image, content: view, key: display.info.id == key)
    }
  }

  private func prefetch(around cursor: DisplayPoint, session: Int) {
    prefetchElements(under: cursor)
    for display in frozen.values {
      prefetches.append(Task { [weak self] in
        let found = await Task.detached(priority: .utility) {
          await VisionCandidates.rectangles(in: display, firstID: FirstID.vision)
        }.value
        self?.arrived(found, display: display.info.id, session: session)
      })
    }
  }

  /// Reads the Accessibility elements of the frontmost window under `cursor`, once per window. CAP-3.
  private func prefetchElements(under cursor: DisplayPoint) {
    guard let info = frozen[cursor.display]?.info,
      let lookup = elementLookups.claim(under: cursor, in: machine.indexes[cursor.display])
    else { return }
    let firstID = FirstID.elements + lookup.number * FirstID.elementStride
    let quartz = CGPoint(x: info.quartzFrame.minX + cursor.point.x, y: info.quartzFrame.minY + cursor.point.y)
    let session = session
    prefetches.append(Task { [weak self] in
      let found = await Task.detached(priority: .userInitiated) {
        await ElementCandidates.prefetch(at: quartz, display: info, firstID: firstID)
      }.value
      guard let self, session == self.session, self.stage == .open else { return }
      self.apply(.elementsArrived(found, window: lookup.window, display: info.id))
    })
  }

  private func arrived(_ found: [Candidate], display: CGDirectDisplayID, session: Int) {
    guard session == self.session, stage == .open, !found.isEmpty else { return }
    apply(.candidatesArrived(found, display: display))
  }

  private func apply(_ event: OverlayEvent) {
    let effect = machine.send(event)
    render()
    handle(effect)
    if case .mouseMoved(let at) = event, case .choosing = machine.phase { prefetchElements(under: at) }
  }

  private func render() {
    for (id, view) in captureViews where frozen[id] != nil {
      view.render(machine)
    }
  }

  private func handle(_ effect: OverlayEffect?) {
    switch effect {
    case nil: break
    case .annotate(let shot): annotate(shot)
    case .copy(let shot): copy(shot)
    case .close: closeAll()
    }
  }

  private func annotate(_ shot: Shot) {
    guard let display = frozen[shot.displayID], let panel = panels[shot.displayID] else { return cancel() }
    if let previous = annotatingDisplay, previous != shot.displayID, let view = captureViews[previous] {
      panels[previous]?.root.show(view)
    }
    annotatingDisplay = shot.displayID
    let view = AnnotateView(frozen: display, shot: shot)
    if savesOnly { view.promptPanel.savesInstead() }
    view.onCopy = { [weak self] shot in self?.apply(.copy(shot)) }
    view.onCancel = { [weak self] in self?.apply(.cancel) }
    view.onDragOut = { [weak self, weak view] event in
      guard let self, let view else { return }
      self.dragOut(view.shot, from: view, event: event)
    }
    panel.swap(to: view)
  }

  /// Drags the current render out as a file. The overlay turns see-through and click-through so the
  /// drop reaches the app below. It closes once a drop lands, and comes back to annotate when the drag
  /// is abandoned. PRM-1.
  private func dragOut(_ shot: Shot, from view: AnnotateView, event: NSEvent) {
    guard let display = frozen[shot.displayID],
      let exported = ShotOutput.shared.export(shot, from: display, settings: SettingsStore.shared.settings)
    else { return }
    setPanels(seeThrough: true)
    let image = NSImage(cgImage: exported.image, size: NSSize(width: shot.selection.width, height: shot.selection.height))
    ShotDrag.begin(from: view, event: event, fileURL: exported.fileURL, image: image) { [weak self] operation in
      guard let self else { return }
      if operation.isEmpty { self.setPanels(seeThrough: false) } else { self.apply(.cancel) }
    }
  }

  private func setPanels(seeThrough: Bool) {
    for panel in panels.values {
      panel.alphaValue = seeThrough ? 0 : 1
      panel.ignoresMouseEvents = seeThrough
    }
  }

  private func copy(_ shot: Shot) {
    let settings = SettingsStore.shared.settings
    guard let display = frozen[shot.displayID],
      let exported = ShotOutput.shared.send(
        shot, from: display, settings: settings, delivery: ShotDelivery(savesOnly: savesOnly, settings: settings))
    else { return closeAll() }
    closeAll()
    onCopied?(exported, display)
  }

  private func closeAll() {
    let signpost = Signposts.begin(.overlayDismiss)
    session += 1
    prefetches.forEach { $0.cancel() }
    prefetches = []
    elementLookups = ElementLookups()
    panels.values.forEach { $0.dismiss() }
    setPanels(seeThrough: false)
    captureViews.values.forEach { $0.prepare(frozen: nil, scale: 1, elementsAvailable: true) }
    if machine.isOpen { machine.send(.cancel) }
    frozen = [:]
    annotatingDisplay = nil
    savesOnly = false
    stage = .idle
    Signposts.end(.overlayDismiss, signpost)
  }

  private func showPermissionNotice() {
    let mouse = NSEvent.mouseLocation
    let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
    guard let id = screen.flatMap(Self.displayID), let panel = panels[id] ?? panels.values.first else { return closeAll() }
    stage = .notice
    let notice = PermissionNotice(
      canMarkUpCopiedImage: CopiedImage.isAvailable(),
      onOpenSettings: { [weak self] in
        self?.closeAll()
        PermissionHelper.shared.guide(.screenRecording)
      },
      onMarkUp: { [weak self] in self?.markUpCopiedImage() },
      onCancel: { [weak self] in self?.closeAll() })
    panel.present(frozen: nil, content: notice, key: true)
  }

  /// The overlay's one Accessibility offer, taken: close the capture and walk through the grant. The
  /// offer never shows again, so declining in System Settings ends the asking.
  private func allowElements() {
    closeAll()
    SettingsStore.shared.settings.offersElementSnapping = false
    PermissionHelper.shared.guide(.accessibility)
  }

  private func buildPanels() {
    panels.values.forEach { $0.dismiss() }
    panels = [:]
    captureViews = [:]
    for screen in NSScreen.screens {
      guard let id = Self.displayID(of: screen) else { continue }
      let view = CaptureView(displayID: id)
      view.send = { [weak self] event in self?.apply(event) }
      view.onAllowElements = { [weak self] in self?.allowElements() }
      panels[id] = OverlayPanel(screen: screen, displayID: id)
      captureViews[id] = view
    }
  }

  private func screensChanged() {
    if isOpen { closeAll() }
    buildPanels()
  }

  private func refreshWindows() {
    let windows = windows
    Task { await windows.refresh() }
  }

  private func cursor(on displays: [DisplayInfo]) -> DisplayPoint {
    let quartz = CGEvent(source: nil)?.location ?? .zero
    guard let display = displays.first(where: { $0.quartzFrame.contains(quartz) }) ?? displays.first else {
      return DisplayPoint(display: 0, point: .zero)
    }
    return DisplayPoint(display: display.id, point: display.local(quartz))
  }

  private static func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
    (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
  }

  private static func overlayDisplay(_ display: FrozenDisplay) -> OverlayDisplay {
    OverlayDisplay(id: display.info.id, bounds: display.info.localBounds, grid: display.info.grid)
  }
}
