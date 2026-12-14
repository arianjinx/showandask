import Carbon.HIToolbox

/// A plain key, such as E, that works only while the pointer rests on the thumbnail. The panel never
/// takes focus, so a Carbon hot key catches the key press without any permission, and is released
/// the moment the pointer leaves, giving the key back to the app in front. OUT-3.
final class HoverKey {
  private static let signature: OSType = 0x534E_5448
  private static let hotKeyID: UInt32 = 1

  private let keyCode: UInt32
  private let onPress: () -> Void
  private var hotKey: EventHotKeyRef?
  private var handler: EventHandlerRef?

  init(keyCode: Int, onPress: @escaping () -> Void) {
    self.keyCode = UInt32(keyCode)
    self.onPress = onPress
  }

  var isActive: Bool { hotKey != nil }

  func activate() {
    guard hotKey == nil else { return }
    var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let me = Unmanaged.passUnretained(self).toOpaque()
    InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
      var id = EventHotKeyID()
      GetEventParameter(
        event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
        MemoryLayout<EventHotKeyID>.size, nil, &id)
      guard id.signature == HoverKey.signature, id.id == HoverKey.hotKeyID, let userData else {
        return OSStatus(eventNotHandledErr)
      }
      let key = Unmanaged<HoverKey>.fromOpaque(userData).takeUnretainedValue()
      MainActor.assumeIsolated { key.onPress() }
      return noErr
    }, 1, &spec, me, &handler)
    RegisterEventHotKey(
      keyCode, 0, EventHotKeyID(signature: Self.signature, id: Self.hotKeyID), GetApplicationEventTarget(), 0, &hotKey)
  }

  func deactivate() {
    if let hotKey { UnregisterEventHotKey(hotKey) }
    if let handler { RemoveEventHandler(handler) }
    hotKey = nil
    handler = nil
  }
}
