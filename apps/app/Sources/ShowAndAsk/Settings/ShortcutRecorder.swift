import AppKit
import ShowAndAskCore
import SwiftUI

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
        HStack(spacing: 10) {
          KeyLabel(text: label, recording: monitor != nil)
          Button(monitor == nil ? "Record" : "Cancel", action: toggle)
            .buttonStyle(.link)
            .accessibilityLabel(monitor == nil ? "Record \(title) shortcut, now \(label)" : "Cancel recording \(title) shortcut")
        }
        if let refusal {
          Text(refusal).font(.caption).foregroundStyle(.red)
        }
      }
    } label: {
      Text(title)
    }
    .onDisappear(perform: stop)
    .onReceive(NotificationCenter.default.publisher(for: SettingsWindow.willClose)) { _ in stop() }
  }

  private var label: String {
    if monitor != nil { return "Press new shortcut…" }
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
    guard UInt32(event.keyCode) != KeyCode.escape else { return stop() }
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
