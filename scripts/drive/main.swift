// The verification driver. scripts/drive.sh compiles it with the app's own shell files, so every render goes
// through the real StatusMenu, OnboardingView, Settings panes, PermissionNotice, HintBar, ThumbnailCard and
// AnnotateToolbar, drawn offscreen with cacheDisplay under each appearance.
import AppKit
import ShowAndAskCore
import ShowAndAskMac
import SwiftUI

let looks: [(String, NSAppearance.Name)] = [("light", .aqua), ("dark", .darkAqua)]

func write(_ rep: NSBitmapImageRep, _ path: String) {
  try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
  print("wrote \(path)")
}

/// Lays out `view` in a window that is never shown, then draws it with the window background behind it.
func snapshot(_ view: NSView, _ look: NSAppearance.Name, _ path: String, background: NSColor? = .windowBackgroundColor) {
  let window = NSWindow(contentRect: NSRect(origin: .zero, size: view.frame.size), styleMask: [.borderless], backing: .buffered, defer: false)
  window.appearance = NSAppearance(named: look)
  let holder = NSView(frame: NSRect(origin: .zero, size: view.frame.size))
  holder.wantsLayer = true
  NSAppearance(named: look)!.performAsCurrentDrawingAppearance {
    holder.layer?.backgroundColor = (background ?? .clear).cgColor
  }
  view.frame.origin = .zero
  holder.addSubview(view)
  window.contentView = holder
  holder.layoutSubtreeIfNeeded()
  RunLoop.main.run(until: Date().addingTimeInterval(0.15))
  holder.layoutSubtreeIfNeeded()
  let rep = holder.bitmapImageRepForCachingDisplay(in: holder.bounds)!
  NSAppearance(named: look)!.performAsCurrentDrawingAppearance { holder.cacheDisplay(in: holder.bounds, to: rep) }
  write(rep, path)
  view.removeFromSuperview()
  window.close()
}

func hosted(_ view: some View, width: CGFloat? = nil) -> NSView {
  let host = NSHostingView(rootView: view)
  let size = host.fittingSize
  host.frame = NSRect(x: 0, y: 0, width: width ?? size.width, height: size.height)
  return host
}

func freshStore(_ change: (inout AppSettings) -> Void = { _ in }) -> SettingsStore {
  let defaults = UserDefaults(suiteName: "drive.\(UUID().uuidString)")!
  let store = SettingsStore(defaults: defaults)
  change(&store.settings)
  return store
}

func mirror<T>(_ value: Any, _ name: String, as type: T.Type) -> T {
  Mirror(reflecting: value).children.first { $0.label == name }!.value as! T
}

/// The status item's own image, tinted the way the menu bar tints a template image, on a light and a dark bar,
/// at rest and in the accent color while a capture is open.
func glyph(_ directory: String) {
  let menu = StatusMenu(model: { MenuModel(settings: AppSettings(), active: .fallback, granted: [], systemKeysOn: false) }, perform: { _ in })
  let item = mirror(menu, "item", as: NSStatusItem.self)
  let image = item.button!.image!
  let scale: CGFloat = 4, bar: CGFloat = 24, cell: CGFloat = 60
  let states: [(String, NSColor?)] = [("idle", nil), ("capturing", .controlAccentColor)]
  let width = cell * CGFloat(states.count * 2), height = bar
  let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(width * scale), pixelsHigh: Int(height * scale), bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  rep.size = NSSize(width: width, height: height)
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
  var x: CGFloat = 0
  for (_, tint) in states {
    for (barColor, ink) in [(NSColor(white: 0.93, alpha: 1), NSColor.black), (NSColor(white: 0.16, alpha: 1), NSColor.white)] {
      barColor.setFill()
      NSRect(x: x, y: 0, width: cell, height: bar).fill()
      let tinted = NSImage(size: image.size, flipped: false) { rect in
        image.draw(in: rect)
        (tint ?? ink).set()
        rect.fill(using: .sourceAtop)
        return true
      }
      tinted.draw(at: NSPoint(x: x + (cell - image.size.width) / 2, y: (bar - image.size.height) / 2), from: .zero, operation: .sourceOver, fraction: 1)
      x += cell
    }
  }
  NSGraphicsContext.restoreGraphicsState()
  print("glyph \(image.size.width)x\(image.size.height) pt, states \(states.map(\.0).joined(separator: ", ")), light bar then dark bar")
  write(rep, "\(directory)/glyph.png")
}

func render(_ directory: String) {
  try! FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
  glyph(directory)
  let status = SystemStatus.shared
  let steps: [(String, OnboardingStep, Bool)] = [
    ("keys", .keys, false), ("freeing", .freeingKeys, false), ("ready", .ready, false), ("relaunched", .ready, true),
  ]
  for (name, look) in looks {
    for (step, value, relaunched) in steps {
      let view = OnboardingView(store: freshStore(), status: status, relaunched: relaunched, finish: {}, step: value)
      snapshot(hosted(view), look, "\(directory)/onboarding-\(step)-\(name).png")
    }
    for pane in SettingsPane.allCases {
      snapshot(hosted(pane.view(store: freshStore(), onRecording: { _ in })), look, "\(directory)/settings-\(pane.rawValue)-\(name).png")
    }
    let rows = PaneFrame {
      Section("Allowed") {
        ForEach(Permission.allCases, id: \.self) { PermissionRow(permission: $0, granted: true) }
      }
      Section("Missing") {
        ForEach(Permission.allCases, id: \.self) { PermissionRow(permission: $0, granted: false) }
      }
    }
    snapshot(hosted(rows), look, "\(directory)/settings-permission-rows-\(name).png")
    for markUp in [false, true] {
      let notice = PermissionNotice(canMarkUpCopiedImage: markUp, onOpenSettings: {}, onMarkUp: {}, onCancel: {})
      notice.frame = NSRect(x: 0, y: 0, width: 620, height: 440)
      snapshot(notice, look, "\(directory)/notice-screen-recording\(markUp ? "-markup" : "")-\(name).png", background: .systemTeal)
    }
    for offer in [false, true] {
      let bar = HintBar()
      _ = bar.show(.choosing(windowMode: false, paddingOn: false))
      bar.showsAccessibilityNotice = offer
      bar.frame.size = bar.fittingSize
      snapshot(bar, look, "\(directory)/hintbar\(offer ? "-accessibility" : "")-\(name).png", background: .systemTeal)
    }
    let helper = PermissionHelperPanel(offersRelaunchLink: true, onClose: {}, onRelaunch: {})
    let content = helper.contentView!
    content.frame = NSRect(origin: .zero, size: PermissionHelperPanel.size)
    snapshot(content, look, "\(directory)/helper-\(name).png", background: .systemTeal)
    let card = ThumbnailCard()
    let size = card.arrange(forImage: CGSize(width: 320, height: 200))
    card.frame = NSRect(origin: .zero, size: size)
    card.picture.image = NSImage(size: NSSize(width: 320, height: 200), flipped: false) { rect in
      NSColor.systemIndigo.setFill()
      rect.fill()
      NSColor.white.setFill()
      rect.insetBy(dx: 40, dy: 40).fill()
      return true
    }
    card.show(promptCopied: true, delivery: .copy, saveFailed: false)
    card.showCountdown(left: 4, paused: false)
    snapshot(card, look, "\(directory)/thumbnail-\(name).png", background: .systemTeal)
    let failed = ThumbnailCard()
    failed.frame = NSRect(origin: .zero, size: failed.arrange(forImage: CGSize(width: 320, height: 200)))
    failed.picture.image = card.picture.image
    failed.show(promptCopied: true, delivery: .save, saveFailed: true)
    failed.showCountdown(left: 4, paused: true)
    snapshot(failed, look, "\(directory)/thumbnail-save-failed-\(name).png", background: .systemTeal)
    let toolbar = AnnotateToolbar()
    toolbar.show(tool: .arrow, color: MarkColor.allCases[0], canUndo: true, canRedo: false)
    snapshot(toolbar, look, "\(directory)/toolbar-\(name).png", background: .systemTeal)
    for saves in [false, true] {
      let panel = PromptPanel()
      if saves { panel.savesInstead() }
      panel.frame = NSRect(x: 0, y: 0, width: 440, height: panel.preferredHeight(width: 440))
      snapshot(panel, look, "\(directory)/prompt\(saves ? "-save" : "")-\(name).png", background: .systemTeal)
    }
    let pill = NSTextField(labelWithAttributedString: AnnotateView.pillText("1280 × 720"))
    pill.wantsLayer = true
    pill.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.7).cgColor
    pill.frame.size = pill.fittingSize
    snapshot(pill, look, "\(directory)/move-pill-\(name).png", background: .systemTeal)
    snapshot(settingsToolbar(), look, "\(directory)/settings-toolbar-\(name).png")
    snapshot(warningRow(), look, "\(directory)/menu-warning-\(name).png")
    hover(directory, name, look)
  }
}

/// The hover label and breadcrumb on a 14-inch MacBook Pro, whose menu bar and notch fill the top 37 points:
/// a maximized window, the menu bar itself, a short element under it and a window at the right edge.
func hover(_ directory: String, _ name: String, _ look: NSAppearance.Name) {
  let display = NSSize(width: 1512, height: 982)
  let band = 37.0
  let cases: [(String, Rect, String)] = [
    ("maximized", Rect(x: 0, y: band, width: 1512, height: 945), "Safari  1512 × 945"),
    ("menubar", Rect(x: 0, y: 0, width: 1512, height: band), "Menu bar  1512 × 37"),
    ("short", Rect(x: 60, y: 40, width: 80, height: 18), "Back button  80 × 18"),
    ("right", Rect(x: 1300, y: band, width: 212, height: 400), "Inspector  212 × 400"),
  ]
  for (label, crop, text) in cases {
    let desktop = NSImageView(frame: NSRect(origin: .zero, size: display))
    desktop.image = NSImage(size: display, flipped: true) { rect in
      NSColor.systemTeal.setFill()
      rect.fill()
      NSColor.windowBackgroundColor.withAlphaComponent(0.85).setFill()
      NSRect(x: 0, y: 0, width: rect.width, height: band).fill()
      let menus = "  File   Edit   View   History   Bookmarks   Window   Help" as NSString
      menus.draw(at: NSPoint(x: 12, y: 9), withAttributes: [.font: NSFont.menuBarFont(ofSize: 0), .foregroundColor: NSColor.labelColor])
      NSColor.black.setFill()
      NSBezierPath(roundedRect: NSRect(x: rect.midX - 100, y: -8, width: 200, height: band + 8), xRadius: 8, yRadius: 8).fill()
      return true
    }
    let canvas = OverlayCanvas(frame: NSRect(origin: .zero, size: display))
    canvas.topBand = band
    let holder = NSView(frame: NSRect(origin: .zero, size: display))
    holder.addSubview(desktop)
    holder.addSubview(canvas)
    var scene = OverlayScene()
    scene.hole = crop
    scene.outline = crop
    scene.crop = crop
    scene.label = text
    scene.labelChips = ["click"]
    scene.breadcrumb = ["Safari", "Window", String(text.split(separator: " ")[0])]
    NSAppearance(named: look)!.performAsCurrentDrawingAppearance {
      canvas.applyColors()
      canvas.draw(scene)
    }
    snapshot(holder, look, "\(directory)/hover-\(label)-\(name).png", background: nil)
  }
}

/// Each Settings toolbar item's image above its label, the way the preference toolbar stacks them.
func settingsToolbar() -> NSView {
  let window = SettingsWindow(store: freshStore(), onRecording: { _ in })
  let bar = NSToolbar(identifier: "drive")
  let cells = SettingsPane.allCases.map { pane -> NSView in
    let item = window.toolbar(bar, itemForItemIdentifier: .init(pane.rawValue), willBeInsertedIntoToolbar: true)!
    let image = NSImageView(image: item.image!)
    image.contentTintColor = .secondaryLabelColor
    let label = NSTextField(labelWithString: item.label)
    label.font = .systemFont(ofSize: 11)
    let cell = NSStackView(views: [image, label])
    cell.orientation = .vertical
    cell.spacing = 3
    return cell
  }
  let row = NSStackView(views: cells)
  row.spacing = 18
  row.edgeInsets = NSEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
  row.frame.size = row.fittingSize
  return row
}

/// The menu's keys warning row: its image beside its title, at the menu font.
func warningRow() -> NSView {
  let settings = KeySet.choosing(systemKeys: true, in: AppSettings())
  let menu = StatusMenu(model: {
    MenuModel(settings: settings, active: KeySet.active(settings, systemKeysOn: true), granted: Set(Permission.allCases), systemKeysOn: true)
  }, perform: { _ in })
  let nsMenu = mirror(menu, "menu", as: NSMenu.self)
  menu.menuNeedsUpdate(nsMenu)
  let entry = nsMenu.items.first { $0.title == MenuModel.keysWarning }!
  let image = NSImageView(image: entry.image!)
  image.contentTintColor = .labelColor
  let title = NSTextField(labelWithString: entry.title)
  title.font = .menuFont(ofSize: 0)
  let row = NSStackView(views: [image, title])
  row.spacing = 6
  row.edgeInsets = NSEdgeInsets(top: 4, left: 10, bottom: 4, right: 14)
  row.frame.size = row.fittingSize
  return row
}

func describe(_ item: NSMenuItem) -> String {
  if item.isSeparatorItem { return "  ────" }
  var line = "  " + (item.attributedTitle?.string.replacingOccurrences(of: "\t", with: "  ") ?? item.title)
  if let badge = item.badge?.stringValue { line += "   [\(badge)]" }
  if !item.keyEquivalent.isEmpty {
    let mask = item.keyEquivalentModifierMask
    let mods = [(NSEvent.ModifierFlags.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
      .filter { mask.contains($0.0) }.map(\.1).joined()
    line += "   \(mods)\(item.keyEquivalent.uppercased())"
  }
  if !item.isEnabled { line += "   (dimmed)" }
  if item.isHidden { line += "   (hidden outside the installed app)" }
  if let subtitle = item.subtitle { line += "\n      \(subtitle)" }
  return line
}

func menus() {
  let takeover = KeySet.choosing(systemKeys: true, in: AppSettings())
  let all = Set(Permission.allCases)
  let states: [(String, AppSettings, Set<Permission>, Bool)] = [
    ("Ready, screenshot keys taken over", takeover, all, false),
    ("Screen Recording missing", takeover, [.accessibility], false),
    ("Accessibility missing only", takeover, [.screenRecording], false),
    ("Takeover chosen, macOS keys still on", takeover, all, true),
    ("Fallback keys", AppSettings(), all, true),
  ]
  for (name, settings, granted, systemKeysOn) in states {
    let menu = StatusMenu(model: {
      MenuModel(settings: settings, active: KeySet.active(settings, systemKeysOn: systemKeysOn), granted: granted, systemKeysOn: systemKeysOn)
    }, perform: { _ in })
    let nsMenu = mirror(menu, "menu", as: NSMenu.self)
    menu.menuNeedsUpdate(nsMenu)
    print("\(name):")
    nsMenu.items.map(describe).forEach { print($0) }
    print("")
  }
}

func alert() {
  let alert = GeneralPane.resetAlert()
  print(alert.messageText)
  print(alert.informativeText)
  print(alert.buttons.map(\.title).joined(separator: " | "))
}

NSApplication.shared.setActivationPolicy(.accessory)
switch CommandLine.arguments[1] {
case "render": render(CommandLine.arguments[2])
case "menus": menus()
default: alert()
}
