import AppKit
import Carbon.HIToolbox
import Foundation
import SnapnoteCore

@MainActor
protocol HotkeyRegistrar: AnyObject {
  var onPress: ((UInt32) -> Void)? { get set }
  func register(_ combo: KeyCombo, id: UInt32) -> Bool
  func unregisterAll()
}

/// Global hotkeys through Carbon RegisterEventHotKey, which needs no permission. T1.3.
@MainActor
public final class HotkeyCenter {
  private let handler: (ShortcutAction) -> Void
  private let registrar: any HotkeyRegistrar

  public convenience init(handler: @escaping (ShortcutAction) -> Void) {
    self.init(registrar: CarbonHotkeyRegistrar(), handler: handler)
  }

  init(registrar: any HotkeyRegistrar, handler: @escaping (ShortcutAction) -> Void) {
    self.registrar = registrar
    self.handler = handler
    registrar.onPress = { [weak self] id in self?.fire(id: id) }
  }

  /// Unregisters every key and registers `set`. Returns the actions whose key the system refused.
  @discardableResult
  public func apply(_ set: ShortcutSet) -> [ShortcutAction] {
    registrar.unregisterAll()
    return ShortcutAction.allCases.filter { action in
      guard let combo = set.bindings[action] else { return false }
      return !registrar.register(combo, id: Self.id(of: action))
    }
  }

  static func id(of action: ShortcutAction) -> UInt32 {
    UInt32(ShortcutAction.allCases.firstIndex(of: action)!) + 1
  }

  static func action(for id: UInt32) -> ShortcutAction? {
    let index = Int(id) - 1
    return ShortcutAction.allCases.indices.contains(index) ? ShortcutAction.allCases[index] : nil
  }

  private func fire(id: UInt32) {
    if let action = Self.action(for: id) { handler(action) }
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
  static let screenshotShortcutIDs = ["28", "29", "30", "31", "184"]

  /// Reads the live system state, re-syncing first so polling sees a change made in System Settings.
  public static func anyEnabled() -> Bool {
    CFPreferencesAppSynchronize(domain as CFString)
    let hotKeys = CFPreferencesCopyAppValue(key as CFString, domain as CFString) as? [String: Any]
    return anyEnabled(in: hotKeys)
  }

  static func anyEnabled(in hotKeys: [String: Any]?) -> Bool {
    screenshotShortcutIDs.contains { id in
      guard let entry = hotKeys?[id] as? [String: Any], let enabled = entry["enabled"] else { return true }
      return (enabled as? NSNumber)?.boolValue ?? true
    }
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
