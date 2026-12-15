import AppKit
import ServiceManagement
import ShowAndAskCore
import ShowAndAskMac
import SwiftUI

/// The panes of the Settings window, in toolbar order. SET-1.
enum SettingsPane: String, CaseIterable {
  case general, shortcuts, capture, output

  var title: String {
    switch self {
    case .general: "General"
    case .shortcuts: "Shortcuts"
    case .capture: "Snapping"
    case .output: "Output"
    }
  }

  var glyph: Glyph {
    switch self {
    case .general: .gear
    case .shortcuts: .keyboard
    case .capture: .viewfinder
    case .output: .shareUp
    }
  }
}

/// One pane as the Settings window hosts it, one concrete type for every pane.
struct SettingsPage: View {
  let pane: SettingsPane
  let store: SettingsStore
  let onRecording: (Bool) -> Void

  var body: some View {
    switch pane {
    case .general: GeneralPane(store: store, status: .shared)
    case .shortcuts: ShortcutsPane(store: store, status: .shared, onRecording: onRecording)
    case .capture: CapturePane(store: store)
    case .output: OutputPane(store: store)
    }
  }
}

/// One pane's frame: a grouped form at the Settings width, with the maker's credit under it.
struct PaneFrame<Content: View>: View {
  static var width: CGFloat { 480 }
  @ViewBuilder let content: Content

  var body: some View {
    VStack(spacing: 0) {
      Form { content }
        .formStyle(.grouped)
        .scrollDisabled(true)
      CreditLine().padding(.bottom, 14)
    }
    .frame(width: Self.width)
    .fixedSize(horizontal: false, vertical: true)
  }
}

private struct CreditLine: NSViewRepresentable {
  func makeNSView(context: Context) -> NSButton { Signature.shared.creditButton() }
  func updateNSView(_ nsView: NSButton, context: Context) {}
}

/// Launch at login through SMAppService. Only the packaged app may touch Login Items.
enum LoginItem {
  static var isOn: Bool { SMAppService.mainApp.status == .enabled }

  static func set(_ on: Bool) {
    guard Signature.isPackaged else { return }
    do { try on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() } catch {
      FileHandle.standardError.write(Data("login item: \(error)\n".utf8))
    }
  }
}

/// SET-5, the permissions each feature asks for, and Reset to Defaults.
struct GeneralPane: View {
  @Bindable var store: SettingsStore
  let status: SystemStatus

  var body: some View {
    PaneFrame {
      Section {
        Toggle("Start at login", isOn: launchAtLogin)
          .disabled(!Signature.isPackaged)
      } footer: {
        if !Signature.isPackaged {
          Text("Start at login works only in the installed app.").foregroundStyle(.secondary)
        }
      }
      Section {
        ForEach(Permission.allCases, id: \.self) { permission in
          PermissionRow(permission: permission, granted: status.granted.contains(permission))
        }
      } header: {
        Text("Permissions")
      } footer: {
        Text("Each is optional. ShowAndAsk sends nothing over the network, and a shot leaves this Mac only when you paste it.")
          .foregroundStyle(.secondary)
      }
      Section {
      } footer: {
        HStack {
          Spacer()
          Button("Reset to Defaults…", action: confirmReset)
        }
      }
    }
    .onAppear(perform: status.beginWatching)
    .onDisappear(perform: status.endWatching)
  }

  private var launchAtLogin: Binding<Bool> {
    Binding(
      get: { Signature.isPackaged ? LoginItem.isOn : store.settings.launchAtLogin },
      set: { on in
        LoginItem.set(on)
        store.settings.launchAtLogin = on
      })
  }

  static func resetAlert() -> NSAlert {
    let alert = NSAlert()
    alert.messageText = "Reset ShowAndAsk to its defaults?"
    alert.informativeText =
      "Shortcuts, capture and output settings go back to their defaults. Start at Login, permissions and the menu bar spot stay as they are."
    alert.addButton(withTitle: "Reset").hasDestructiveAction = true
    alert.addButton(withTitle: "Cancel")
    return alert
  }

  private func confirmReset() {
    guard let window = NSApp.keyWindow else { return }
    let wasUsingSystemKeys = store.settings.useSystemKeys
    Self.resetAlert().beginSheetModal(for: window) { response in
      guard response == .alertFirstButtonReturn else { return }
      store.reset()
      if wasUsingSystemKeys, !SystemScreenshotKeys.setEnabled(true) { SystemScreenshotKeys.openSettings() }
      status.refresh()
    }
  }
}

/// One permission: what it unlocks in one line, and either Allowed or the button that walks through the grant.
struct PermissionRow: View {
  let permission: Permission
  let granted: Bool

  var body: some View {
    LabeledContent {
      if granted {
        Label {
          Text("Allowed")
        } icon: {
          Image(nsImage: Glyph.check.image(16, filled: true)).renderingMode(.template)
        }
        .labelStyle(.titleAndIcon)
        .foregroundStyle(.secondary)
      } else {
        Button("Allow…") { PermissionHelper.shared.guide(permission) }
      }
    } label: {
      Label {
        RowLabel(title: permission.name, subtitle: permission.unlocks)
      } icon: {
        Image(nsImage: permission.glyph.image(16)).renderingMode(.template).foregroundStyle(.tint)
      }
    }
  }
}

/// SET-2: the takeover switch, its warnings, and a recorder per action.
struct ShortcutsPane: View {
  @Bindable var store: SettingsStore
  let status: SystemStatus
  let onRecording: (Bool) -> Void

  var body: some View {
    PaneFrame {
      Section {
        Toggle(isOn: useSystemKeys) {
          RowLabel(
            title: "Use macOS screenshot keys",
            subtitle: "\(KeySet.screenshotKeys) open ShowAndAsk instead of the macOS tool.")
        }
        if KeySet.takeoverUnfinished(store.settings, systemKeysOn: status.systemKeysOn) {
          notice(
            "macOS still uses \(KeySet.screenshotKeys), so ShowAndAsk uses \(KeySet.display(.captureArea, in: .fallback)) for now.",
            glyph: .warning, filled: true, tint: .orange, action: "Turn Off macOS Keys", systemKeys: false)
        } else if !store.settings.useSystemKeys && !status.systemKeysOn {
          notice(
            "ShowAndAsk no longer uses \(KeySet.screenshotKeys), and the macOS screenshot keys are still off.",
            glyph: .info, filled: false, tint: .secondary, action: "Turn On macOS Keys", systemKeys: true)
        }
      } footer: {
        Text("When off, ShowAndAsk uses \(KeySet.display(.captureArea, in: .fallback)).")
          .foregroundStyle(.secondary)
      }
      Section {
        recorder(.captureArea)
        windowRow
        recorder(.captureFullScreen)
        recorder(.repeatLastArea)
        recorder(.openTray)
      }
    }
    .onAppear(perform: status.beginWatching)
    .onDisappear(perform: status.endWatching)
  }

  private func recorder(_ action: ShortcutAction) -> some View {
    ShortcutRecorder(
      title: action.isLater ? "\(action.title) (coming soon)" : action.title,
      combo: store.settings.shortcuts.bindings[action],
      record: { record($0, for: action) },
      onRecording: onRecording)
  }

  /// Window and element mode has no key of its own: it is the area key, then Space.
  private var windowRow: some View {
    LabeledContent {
      KeyLabel(text: store.settings.shortcuts.bindings[.captureArea].map { "\($0.display)  Space" } ?? "Not set")
    } label: {
      RowLabel(title: "Capture window or element", subtitle: "Space while capturing switches mode")
    }
  }

  private var useSystemKeys: Binding<Bool> {
    Binding(
      get: { store.settings.useSystemKeys },
      set: {
        store.settings = KeySet.choosing(systemKeys: $0, in: store.settings)
        switchSystemKeys(on: !$0)
      })
  }

  private func notice(_ text: String, glyph: Glyph, filled: Bool, tint: some ShapeStyle, action: String, systemKeys: Bool) -> some View {
    HStack(alignment: .firstTextBaseline) {
      Label { Text(text).fixedSize(horizontal: false, vertical: true) } icon: { Image(nsImage: glyph.image(16, filled: filled)).renderingMode(.template).foregroundStyle(tint) }
      Spacer()
      Button(action) { switchSystemKeys(on: systemKeys) }
    }
  }

  /// Flips the macOS screenshot shortcuts, and opens Keyboard Shortcuts if macOS did not take the change.
  private func switchSystemKeys(on: Bool) {
    if !SystemScreenshotKeys.setEnabled(on) { SystemScreenshotKeys.openSettings() }
    status.refresh()
  }

  private func record(_ combo: KeyCombo, for action: ShortcutAction) -> String? {
    switch KeySet.refusal(for: combo, action: action, in: store.settings.shortcuts) {
    case .needsModifier: return "Add ⌃, ⌥ or ⌘ to the shortcut."
    case .takenBy(let other): return "\(other.title) already uses this shortcut."
    case nil:
      store.settings.shortcuts.bindings[action] = combo
      return nil
    }
  }
}

/// SET-4.
struct CapturePane: View {
  @Bindable var store: SettingsStore

  var body: some View {
    PaneFrame {
      Section {
        LabeledContent {
          HStack {
            Text("\(Int(store.settings.padding)) pt").monospacedDigit()
            Stepper("Snap padding around elements", value: $store.settings.padding, in: AppSettings.paddingRange, step: 1)
              .labelsHidden()
          }
        } label: {
          RowLabel(title: "Snap padding around elements", subtitle: "A click takes an element tight. Press P while choosing to add this.")
        }
        Toggle(isOn: $store.settings.edgeSnapping) {
          RowLabel(title: "Edge snapping", subtitle: "The edge you drag pulls to nearby edges")
        }
      }
    }
  }
}

/// SET-3.
struct OutputPane: View {
  @Bindable var store: SettingsStore

  var body: some View {
    PaneFrame {
      Section {
        Toggle(isOn: $store.settings.burnPrompt) {
          RowLabel(title: "Add the prompt to the image", subtitle: "A caption bar under the shot, so any chat can read it")
        }
        Toggle("Also copy the prompt as text", isOn: $store.settings.copyPromptText)
        Toggle(isOn: $store.settings.savePNG) {
          RowLabel(title: "Save a PNG file too", subtitle: "Into Pictures › ShowAndAsk. Add ⌃ to the capture keys to save without copying.")
        }
        Picker("Export scale", selection: $store.settings.exportScale) {
          ForEach(ExportScale.allCases, id: \.self) { Text("\($0.rawValue)x").tag($0) }
        }
        .pickerStyle(.segmented)
      }
    }
  }
}

/// A row title with a quiet line under it.
struct RowLabel: View {
  let title: String
  let subtitle: String

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(title)
      Text(subtitle).font(.caption).foregroundStyle(.secondary)
    }
  }
}

/// A shortcut drawn as a keycap.
struct KeyLabel: View {
  let text: String
  var recording = false

  var body: some View {
    Text(text)
      .monospacedDigit()
      .padding(.horizontal, 8)
      .padding(.vertical, 2)
      .background(recording ? AnyShapeStyle(.clear) : AnyShapeStyle(.quaternary), in: .rect(cornerRadius: 5))
      .overlay { if recording { RoundedRectangle(cornerRadius: 11).strokeBorder(Color.accentColor, lineWidth: 1.5) } }
      .clipShape(.rect(cornerRadius: recording ? 11 : 5))
  }
}
