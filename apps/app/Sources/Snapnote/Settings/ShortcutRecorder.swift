import AppKit
import SnapnoteCore
import SwiftUI

/// Turns a key press into a `KeyCombo`. Esc cancels a recording.
enum KeyPress {
  static let escape: UInt16 = 53

  static func combo(keyCode: UInt16, flags: NSEvent.ModifierFlags) -> KeyCombo {
    let pairs: [(NSEvent.ModifierFlags, KeyModifiers)] = [(.command, .command), (.shift, .shift), (.option, .option), (.control, .control)]
    let modifiers = KeyModifiers(pairs.filter { flags.contains($0.0) }.map(\.1))
    return KeyCombo(keyCode: UInt32(keyCode), modifiers: modifiers)
  }
}

/// A shortcut field: click, press a new combo, saved. SET-2.
/// `record` returns why the combo was refused, or nil once it is saved.
struct ShortcutRecorder: View {
  let title: String
  let combo: KeyCombo?
  let record: (KeyCombo) -> String?
  let onRecording: (Bool) -> Void

  @State private var monitor: Any?
  @State private var refusal: String?

  var body: some View {
    LabeledContent {
      VStack(alignment: .trailing, spacing: 4) {
        Button(action: toggle) {
          Text(label).monospacedDigit().frame(minWidth: 96)
        }
        .accessibilityLabel(monitor == nil ? "\(title) shortcut, \(label)" : "Recording \(title) shortcut")
        .accessibilityHint("Press to record a new shortcut")
        if let refusal {
          Text(refusal).font(.caption).foregroundStyle(.red)
        }
      }
    } label: {
      Text(title)
    }
    .onDisappear(perform: stop)
  }

  private var label: String {
    if monitor != nil { return "Type shortcut…" }
    guard let text = combo?.display, !text.isEmpty else { return "Not set" }
    return text
  }

  private func toggle() {
    monitor == nil ? start() : stop()
  }

  private func start() {
    refusal = nil
    onRecording(true)
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
      MainActor.assumeIsolated { pressed(event) }
      return nil
    }
  }

  private func pressed(_ event: NSEvent) {
    guard event.keyCode != KeyPress.escape else { return stop() }
    refusal = record(KeyPress.combo(keyCode: event.keyCode, flags: event.modifierFlags))
    stop()
  }

  private func stop() {
    guard let monitor else { return }
    NSEvent.removeMonitor(monitor)
    self.monitor = nil
    onRecording(false)
  }
}
