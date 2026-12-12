import AppKit
import SnapnoteCore
import SnapnoteMac

/// The menu bar item and its menu, rebuilt from `MenuModel` each time it opens. MENU-1, MENU-2.
final class StatusMenu: NSObject, NSMenuDelegate {
  private static let symbol = "text.viewfinder"
  private static let tintPollInterval: TimeInterval = 0.1
  private static let openGrace: TimeInterval = 2

  private let item = Signature.shared.statusItem(length: NSStatusItem.squareLength)
  private let menu = NSMenu()
  private let model: () -> MenuModel
  private let perform: (MenuCommand) -> Void
  private var tintTimer: Timer?

  init(model: @escaping () -> MenuModel, perform: @escaping (MenuCommand) -> Void) {
    self.model = model
    self.perform = perform
    super.init()
    let image = NSImage(systemSymbolName: Self.symbol, accessibilityDescription: MenuModel.appName)
    image?.isTemplate = true
    item.button?.image = image
    menu.delegate = self
    menu.autoenablesItems = false
    item.menu = menu
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    SystemStatus.shared.refresh()
    rebuild(model())
  }

  /// Tints the icon with the accent color while a capture is open. Call right after starting one:
  /// it follows `OverlayCoordinator.isOpen` until the capture closes.
  func followCapture() {
    tintTimer?.invalidate()
    let started = Date.now
    let timer = Timer(timeInterval: Self.tintPollInterval, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.tint(sinceCaptureStarted: started) }
    }
    RunLoop.main.add(timer, forMode: .common)
    tintTimer = timer
    timer.fire()
  }

  private func tint(sinceCaptureStarted started: Date) {
    let open = OverlayCoordinator.shared.isOpen
    item.button?.contentTintColor = open ? .controlAccentColor : nil
    if !open, Date.now.timeIntervalSince(started) > Self.openGrace { tintTimer?.invalidate() }
  }

  private func rebuild(_ model: MenuModel) {
    menu.removeAllItems()
    menu.addItem(header(model.status))
    if model.warnsAboutSystemKeys { menu.addItem(keysWarning()) }
    menu.addItem(.separator())
    for row in model.rows { menu.addItem(row.map(menuItem) ?? .separator()) }
    Signature.shared.menuFooter(settings: menuItem(MenuModel.settingsRow)).forEach(menu.addItem)
  }

  private func header(_ status: MenuStatus) -> NSMenuItem {
    let title = NSMutableAttributedString(
      string: MenuModel.appName, attributes: [.font: NSFont.menuFont(ofSize: 0).bold])
    let detailColor: NSColor = status == .ready ? .secondaryLabelColor : .systemOrange
    title.append(NSAttributedString(
      string: "  " + status.word, attributes: [.font: NSFont.menuFont(ofSize: 0), .foregroundColor: detailColor]))
    let entry = NSMenuItem()
    entry.attributedTitle = title
    entry.setAccessibilityLabel("\(MenuModel.appName), \(status.word)")
    if let fix = status.fix { wire(entry, to: fix) }
    entry.isEnabled = status.fix != nil
    return entry
  }

  private func keysWarning() -> NSMenuItem {
    let entry = NSMenuItem(title: MenuModel.keysWarning, action: nil, keyEquivalent: "")
    entry.subtitle = MenuModel.keysWarningDetail
    entry.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Warning")
    wire(entry, to: .openKeyboardShortcuts)
    return entry
  }

  private func menuItem(_ row: MenuRow) -> NSMenuItem {
    let entry = NSMenuItem(title: row.title, action: nil, keyEquivalent: "")
    switch row.shortcut {
    case .none: break
    case .global(let combo): Self.setKeyEquivalent(of: entry, to: combo)
    case .globalThenSpace: entry.subtitle = row.shortcut.text.isEmpty ? nil : row.shortcut.text
    case .command(let key): entry.keyEquivalent = key
    }
    wire(entry, to: row.command)
    entry.isEnabled = row.isEnabled
    return entry
  }

  /// Shows a global key in the menu's own shortcut column. A key whose name is longer than one
  /// character, such as F5, has no key equivalent, so its text goes in the subtitle instead.
  private static func setKeyEquivalent(of entry: NSMenuItem, to combo: KeyCombo) {
    let key = combo.display.drop { "⌃⌥⇧⌘".contains($0) }
    guard key.count == 1 else {
      entry.subtitle = combo.display.isEmpty ? nil : combo.display
      return
    }
    entry.keyEquivalent = key.lowercased()
    let pairs: [(KeyModifiers, NSEvent.ModifierFlags)] = [(.command, .command), (.shift, .shift), (.option, .option), (.control, .control)]
    entry.keyEquivalentModifierMask = NSEvent.ModifierFlags(pairs.filter { combo.modifiers.contains($0.0) }.map(\.1))
  }

  private func wire(_ entry: NSMenuItem, to command: MenuCommand) {
    entry.representedObject = command
    entry.target = self
    entry.action = #selector(chosen(_:))
  }

  @objc private func chosen(_ sender: NSMenuItem) {
    guard let command = sender.representedObject as? MenuCommand else { return }
    perform(command)
  }
}

private extension NSFont {
  var bold: NSFont { NSFontManager.shared.convert(self, toHaveTrait: .boldFontMask) }
}
