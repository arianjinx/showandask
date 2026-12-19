import ShowAndAskCore
import ShowAndAskMac
import SwiftUI

/// The first-launch window's content: the key takeover question, then which key to press. It asks for
/// no permission: capture asks for Screen Recording and the overlay offers Accessibility when first
/// needed. ONB-1, ONB-2, ONB-4, ONB-5.
struct OnboardingView: View {
  @Bindable var store: SettingsStore
  let status: SystemStatus
  /// The app restarted after Screen Recording was turned on, so the ready step confirms it.
  let relaunched: Bool
  let finish: () -> Void

  @State private var step: OnboardingStep

  init(
    store: SettingsStore, status: SystemStatus, relaunched: Bool = false, finish: @escaping () -> Void,
    step: OnboardingStep = .keys
  ) {
    self.store = store
    self.status = status
    self.relaunched = relaunched
    self.finish = finish
    _step = State(initialValue: step)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      header
      content
      if step != .finished && !relaunched {
        Text("You can switch keys anytime in Settings › Shortcuts.")
          .font(.footnote)
          .foregroundStyle(.secondary)
      }
    }
    .padding(28)
    .frame(width: 540)
    .fixedSize(horizontal: false, vertical: true)
    .onAppear(perform: status.beginWatching)
    .onDisappear(perform: status.endWatching)
    .onChange(of: status.systemKeysOn) { send(.systemKeysChanged) }
    .onChange(of: step) { if step == .finished { finish() } }
    .animation(reduceMotion ? nil : .snappy, value: step)
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// The app icon on the key question, a glyph for the steps after it.
  @ViewBuilder private var header: some View {
    if step == .keys {
      Image(nsImage: NSApp.applicationIconImage)
        .resizable()
        .frame(width: 64, height: 64)
        .accessibilityHidden(true)
    } else {
      Image(nsImage: glyph.image(40))
        .renderingMode(.template)
        .foregroundStyle(.tint)
        .accessibilityHidden(true)
    }
  }

  private var glyph: Glyph {
    switch step {
    case .keys, .freeingKeys: .keyboard
    case .ready, .finished: .check
    }
  }

  @ViewBuilder private var content: some View {
    switch step {
    case .keys: keysQuestion
    case .freeingKeys: freeingKeys
    case .ready, .finished: ready
    }
  }

  private func key(_ action: ShortcutAction, in set: ShortcutSet = .takeover) -> String { set.bindings[action]?.display ?? "" }

  private var keysQuestion: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Use your screenshot keys for ShowAndAsk?").font(.title2.bold())
      Text("The shortcuts you already know will open ShowAndAsk instead of the system tool. Nothing new to learn.")
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
      Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
        mapping(key(.captureArea), "Capture an area, snapping to windows and elements")
        mapping(key(.captureArea), then: "Space", "Capture a window or one UI element")
        mapping(key(.captureFullScreen), "Capture the full screen")
        mapping(key(.openTray), "Open the tray (coming soon)")
      }
      .padding(12)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(.quaternary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
      if status.systemKeysOn {
        Label {
          Text("ShowAndAsk turns off the macOS screenshot shortcuts for you.")
        } icon: {
          Image(nsImage: Glyph.info.image(16)).renderingMode(.template)
        }
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      HStack {
        Spacer()
        Button("Not Now, Use \(key(.captureArea, in: .fallback))") { choose(.useFallback) }
        Button("Use My Screenshot Keys") { choose(.useScreenshotKeys) }
          .keyboardShortcut(.defaultAction)
      }
    }
  }

  private func mapping(_ keys: String, then second: String? = nil, _ action: String) -> some View {
    GridRow {
      KeycapChip(keys, then: second).gridColumnAlignment(.leading)
      Text(action)
    }
  }

  private var freeingKeys: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Turn off the macOS screenshot keys").font(.title2.bold())
      Text("In Keyboard Shortcuts, choose Screenshots, then turn off \(key(.captureFullScreen)), \(key(.captureArea)) and \(key(.openTray)), and their ⌃ versions. ShowAndAsk moves on as soon as they are off.")
        .fixedSize(horizontal: false, vertical: true)
      HStack {
        ProgressView().controlSize(.small)
        Text("Waiting for the keys to turn off…").foregroundStyle(.secondary)
        Spacer()
        Button("Open Keyboard Shortcuts") { SystemScreenshotKeys.openSettings() }
          .buttonStyle(.link)
      }
      HStack {
        Spacer()
        Button("Use \(key(.captureArea, in: .fallback)) Instead") { choose(.useFallback) }
      }
    }
  }

  private var active: ShortcutSet { KeySet.active(store.settings, systemKeysOn: status.systemKeysOn) }

  private var readyTitle: String {
    if relaunched { return "\(Permission.screenRecording.name) is on" }
    return store.settings.useSystemKeys ? "Your screenshot keys now open ShowAndAsk" : "ShowAndAsk is ready"
  }

  /// What the app does, one benefit per row, then how permissions work and the one button.
  private var ready: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(readyTitle).font(.title2.bold())
      VStack(alignment: .leading, spacing: 12) {
        benefit(
          .viewfinder,
          "Press \(key(.captureArea, in: active)) to capture",
          "It snaps to windows and elements. \(key(.captureFullScreen, in: active)) takes the full screen.")
        benefit(.pencil, "Mark it up and ask", "Draw on the shot, type your question, press ⏎.")
        benefit(.copy, "Paste once", "The shot and your question land in any chat together.")
      }
      if !relaunched {
        Label {
          Text("ShowAndAsk asks for a permission only when a feature needs it, and keeps working if you say no. A shot leaves this Mac only when you paste it.")
            .fixedSize(horizontal: false, vertical: true)
        } icon: {
          Image(nsImage: Glyph.lockShield.image(16)).renderingMode(.template).foregroundStyle(.tint)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
      }
      HStack {
        Spacer()
        Button("Done") { send(.next) }.keyboardShortcut(.defaultAction)
      }
    }
  }

  private func benefit(_ glyph: Glyph, _ title: String, _ subtitle: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Image(nsImage: glyph.image(16)).renderingMode(.template).foregroundStyle(.tint)
        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
      VStack(alignment: .leading, spacing: 2) {
        Text(title).bold()
        Text(subtitle).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func choose(_ event: OnboardingEvent) {
    store.settings = OnboardingFlow.settings(after: event, store.settings)
    if event == .useScreenshotKeys, status.systemKeysOn, !SystemScreenshotKeys.setEnabled(false) {
      SystemScreenshotKeys.openSettings()
    }
    send(event)
  }

  private func send(_ event: OnboardingEvent) {
    status.refresh()
    step = OnboardingFlow.next(from: step, on: event, systemKeysOn: status.systemKeysOn)
  }
}

/// A key combination as a small rounded chip, with an optional second key in words, such as "⇧⌘4 then Space".
struct KeycapChip: View {
  let keys: String
  let second: String?

  init(_ keys: String, then second: String? = nil) {
    self.keys = keys
    self.second = second
  }

  var body: some View {
    HStack(spacing: 4) {
      Text(keys)
      if let second {
        Text("then").foregroundStyle(.secondary)
        Text(second)
      }
    }
    .font(.system(size: 11, weight: .medium))
    .monospacedDigit()
    .padding(.horizontal, 6)
    .padding(.vertical, 2)
    .background { RoundedRectangle(cornerRadius: 4, style: .continuous).fill(.background) }
    .overlay { RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(.separator) }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel([keys, second.map { "then " + $0 }].compactMap { $0 }.joined(separator: " "))
  }
}
