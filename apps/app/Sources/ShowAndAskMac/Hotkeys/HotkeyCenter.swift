import AppKit
import Carbon.HIToolbox
import Foundation
import ShowAndAskCore

@MainActor
protocol HotkeyRegistrar: AnyObject {
  var onPress: ((UInt32) -> Void)? { get set }
  func register(_ combo: KeyCombo, id: UInt32) -> Bool
  func unregisterAll()
}

/// Global hotkeys through Carbon RegisterEventHotKey, which needs no permission. T1.3. Each capture
/// key is also registered with ⌃ added, and the handler hears `saves` for that form. OUT-4.
@MainActor
public final class HotkeyCenter {
  private static let savingOffset: UInt32 = 100
  private let handler: (ShortcutAction, _ saves: Bool) -> Void
  private let registrar: any HotkeyRegistrar

  public convenience init(handler: @escaping (ShortcutAction, _ saves: Bool) -> Void) {
    self.init(registrar: CarbonHotkeyRegistrar(), handler: handler)
  }

  init(registrar: any HotkeyRegistrar, handler: @escaping (ShortcutAction, _ saves: Bool) -> Void) {
    self.registrar = registrar
    self.handler = handler
    registrar.onPress = { [weak self] id in self?.fire(id: id) }
  }

  /// Unregisters every key and registers `set` with its ⌃ forms. Returns the actions whose key the
  /// system refused. A refused ⌃ form is not reported: the plain key still captures.
  @discardableResult
  public func apply(_ set: ShortcutSet) -> [ShortcutAction] {
    registrar.unregisterAll()
    let refused = ShortcutAction.allCases.filter { action in
      guard let combo = set.bindings[action] else { return false }
      return !registrar.register(combo, id: Self.id(of: action))
    }
    for (action, combo) in set.savingBindings where !refused.contains(action) {
      _ = registrar.register(combo, id: Self.id(of: action) + Self.savingOffset)
    }
    return refused
  }

  static func id(of action: ShortcutAction) -> UInt32 {
    UInt32(ShortcutAction.allCases.firstIndex(of: action)!) + 1
  }

  static func action(for id: UInt32) -> ShortcutAction? {
    let index = Int(id) - 1
    return ShortcutAction.allCases.indices.contains(index) ? ShortcutAction.allCases[index] : nil
  }

  private func fire(id: UInt32) {
    let saves = id > Self.savingOffset
    if let action = Self.action(for: saves ? id - Self.savingOffset : id) { handler(action, saves) }
  }
}

func carbonModifiers(_ modifiers: KeyModifiers) -> UInt32 {
  let table: [(KeyModifiers, Int)] = [
    (.command, cmdKey), (.shift, shiftKey), (.option, optionKey), (.control, controlKey),
  ]
  return table.reduce(0) { flags, entry in
    modifiers.contains(entry.0) ? flags | UInt32(entry.1) : flags
  }
}

@MainActor
final class CarbonHotkeyRegistrar: HotkeyRegistrar {
  nonisolated static let signature: OSType = 0x534E_504E

  var onPress: ((UInt32) -> Void)?
  private var refs: [EventHotKeyRef] = []
  private var eventHandler: EventHandlerRef?

  func register(_ combo: KeyCombo, id: UInt32) -> Bool {
    installHandlerIfNeeded()
    var ref: EventHotKeyRef?
    let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
    let status = RegisterEventHotKey(
      combo.keyCode, carbonModifiers(combo.modifiers), hotKeyID, GetApplicationEventTarget(), 0, &ref)
    guard status == noErr, let ref else { return false }
    refs.append(ref)
    return true
  }

  func unregisterAll() {
    refs.forEach { UnregisterEventHotKey($0) }
    refs.removeAll()
  }

  isolated deinit {
    unregisterAll()
    if let eventHandler { RemoveEventHandler(eventHandler) }
  }

  private func installHandlerIfNeeded() {
    guard eventHandler == nil else { return }
    var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let context = Unmanaged.passUnretained(self).toOpaque()
    InstallEventHandler(GetApplicationEventTarget(), carbonHotkeyPressed, 1, &spec, context, &eventHandler)
  }

  fileprivate func pressed(id: UInt32) {
    onPress?(id)
  }
}

private func carbonHotkeyPressed(
  _ next: EventHandlerCallRef?, _ event: EventRef?, _ context: UnsafeMutableRawPointer?
) -> OSStatus {
  guard let event, let context else { return OSStatus(eventNotHandledErr) }
  var hotKeyID = EventHotKeyID()
  let status = GetEventParameter(
    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
    MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
  guard status == noErr, hotKeyID.signature == CarbonHotkeyRegistrar.signature else {
    return OSStatus(eventNotHandledErr)
  }
  let registrar = Unmanaged<CarbonHotkeyRegistrar>.fromOpaque(context).takeUnretainedValue()
  MainActor.assumeIsolated { registrar.pressed(id: hotKeyID.id) }
  return noErr
}

/// Whether macOS's own screenshot shortcuts (⌘⇧3, ⌘⇧4, ⌘⇧5) are still on. ONB-2, T6.1.
public enum SystemScreenshotKeys {
  static let domain = "com.apple.symbolichotkeys"
  static let key = "AppleSymbolicHotKeys"
  static let savedFlagsKey = "screenshotKeysBeforeTakeover"
  /// Each screenshot shortcut's id and its macOS default: character, virtual key code, modifier mask.
  /// ⇧⌘3 save, ⌃⇧⌘3 copy, ⇧⌘4 save, ⌃⇧⌘4 copy, ⇧⌘5 options.
  static let defaults: [String: [Int]] = [
    "28": [51, 20, 1_179_648], "29": [51, 20, 1_441_792],
    "30": [52, 21, 1_179_648], "31": [52, 21, 1_441_792],
    "184": [53, 23, 1_179_648],
  ]
  static let activateSettings = "/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings"

  /// Reads the live system state, re-syncing first so polling sees a change made in System Settings.
  public static func anyEnabled() -> Bool {
    anyEnabled(in: current())
  }

  static func anyEnabled(in hotKeys: [String: Any]?) -> Bool {
    defaults.keys.contains { id in
      guard let entry = hotKeys?[id] as? [String: Any], let enabled = entry["enabled"] else { return true }
      return (enabled as? NSNumber)?.boolValue ?? true
    }
  }

  /// Each screenshot shortcut's on or off state, so turning them back on can return each to what it was.
  static func flags(in hotKeys: [String: Any]?) -> [String: Bool] {
    defaults.keys.reduce(into: [:]) { flags, id in
      let entry = hotKeys?[id] as? [String: Any]
      flags[id] = (entry?["enabled"] as? NSNumber)?.boolValue ?? true
    }
  }

  /// `hotKeys` with every screenshot shortcut switched to `enabled`. Turning them on restores `before`, the
  /// state saved when ShowAndAsk took the keys, so one the user had turned off stays off. A missing entry gets
  /// the macOS default keys, and a user's own keys for that shortcut are kept. Other shortcuts are untouched.
  static func setting(_ hotKeys: [String: Any]?, enabled: Bool, before: [String: Bool]? = nil) -> [String: Any] {
    var next = hotKeys ?? [:]
    for (id, parameters) in defaults {
      var entry = next[id] as? [String: Any] ?? [:]
      entry["enabled"] = NSNumber(value: enabled && (before?[id] ?? true))
      if entry["value"] == nil { entry["value"] = ["parameters": parameters, "type": "standard"] }
      next[id] = entry
    }
    return next
  }

  /// Turns the macOS screenshot shortcuts off or back on and makes the change live at once, the same as the
  /// boxes in Keyboard Shortcuts › Screenshots. Returns whether they now match. ONB-2, SET-2.
  @discardableResult
  public static func setEnabled(_ enabled: Bool) -> Bool {
    let now = current()
    let store = UserDefaults.standard
    if !enabled, anyEnabled(in: now) { store.set(flags(in: now), forKey: savedFlagsKey) }
    let before = enabled ? store.dictionary(forKey: savedFlagsKey) as? [String: Bool] : nil
    CFPreferencesSetAppValue(key as CFString, setting(now, enabled: enabled, before: before) as CFDictionary, domain as CFString)
    CFPreferencesAppSynchronize(domain as CFString)
    if enabled { store.removeObject(forKey: savedFlagsKey) }
    let apply = Process()
    apply.executableURL = URL(fileURLWithPath: activateSettings)
    apply.arguments = ["-u"]
    try? apply.run()
    apply.waitUntilExit()
    return anyEnabled() == enabled
  }

  private static func current() -> [String: Any]? {
    CFPreferencesAppSynchronize(domain as CFString)
    return CFPreferencesCopyAppValue(key as CFString, domain as CFString) as? [String: Any]
  }

  /// Opens System Settings at Keyboard. macOS 13 and later have no link to the Keyboard Shortcuts
  /// sheet itself, so onboarding points the user to Keyboard Shortcuts… › Screenshots.
  public static func openSettings() {
    let urls = [
      "x-apple.systempreferences:com.apple.Keyboard-Settings.extension",
      "x-apple.systempreferences:com.apple.preference.keyboard?Shortcuts",
    ]
    _ = urls.lazy.compactMap(URL.init(string:)).first { NSWorkspace.shared.open($0) }
  }
}
