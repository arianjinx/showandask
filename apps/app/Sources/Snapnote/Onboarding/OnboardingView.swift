import SnapnoteCore
import SnapnoteMac
import SwiftUI

/// The first-launch window's content: the key takeover question, then the two permissions. ONB-1 to ONB-5.
struct OnboardingView: View {
  @Bindable var store: SettingsStore
  let status: SystemStatus
  let finish: () -> Void

  @State private var step = OnboardingStep.keys

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Image(systemName: symbol)
        .font(.system(size: 40, weight: .regular))
        .foregroundStyle(.tint)
        .accessibilityHidden(true)
      content
      if showsKeysFooter {
        Divider()
        Text("You can change your keys anytime in Settings › Shortcuts.")
          .font(.footnote)
          .foregroundStyle(.secondary)
      }
    }
    .padding(28)
    .frame(width: 460)
    .fixedSize(horizontal: false, vertical: true)
    .onAppear(perform: status.beginWatching)
    .onDisappear(perform: status.endWatching)
    .onChange(of: status.systemKeysOn) { send(.systemKeysChanged) }
    .onChange(of: step) { if step == .finished { finish() } }
    .animation(reduceMotion ? nil : .snappy, value: step)
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// The note about changing keys belongs on the key steps only, not the permission steps.
  private var showsKeysFooter: Bool {
    switch step {
    case .keys, .freeingKeys, .keysFreed: true
    case .screenRecording, .accessibility, .finished: false
    }
  }

  private var symbol: String {
    switch step {
    case .keys, .freeingKeys: "keyboard"
    case .keysFreed: "checkmark.circle"
    case .screenRecording: "rectangle.dashed.badge.record"
    case .accessibility, .finished: "accessibility"
    }
  }

  @ViewBuilder private var content: some View {
    switch step {
    case .keys: keysQuestion
    case .freeingKeys: freeingKeys
    case .keysFreed: keysFreed
    case .screenRecording: screenRecording
    case .accessibility, .finished: accessibility
    }
  }

  private func key(_ action: ShortcutAction, in set: ShortcutSet = .takeover) -> String { set.bindings[action]?.display ?? "" }

  private var keysQuestion: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Use your screenshot keys for Snapnote?").font(.title2.bold())
      Text("Keep pressing \(key(.captureArea)) as you do now. Snapnote opens instead, and one paste carries the screenshot, your marks and your ask.")
        .fixedSize(horizontal: false, vertical: true)
      Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
        mapping(key(.captureArea), "Capture an area, snapping to windows and elements")
        mapping("\(key(.captureArea)), then Space", "Capture a window or element")
        mapping(key(.captureFullScreen), "Capture the full screen")
        mapping(key(.openTray), "Open the tray (coming soon)")
      }
      HStack {
        Spacer()
        Button("Not now, use \(key(.captureArea, in: .fallback))") { choose(.useFallback) }
        Button("Use my screenshot keys") { choose(.useScreenshotKeys) }
          .keyboardShortcut(.defaultAction)
      }
    }
  }

  private func mapping(_ keys: String, _ action: String) -> some View {
    GridRow {
      Text(keys).monospacedDigit().foregroundStyle(.secondary).gridColumnAlignment(.trailing)
      Text(action)
    }
  }

  private var freeingKeys: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Untick the macOS screenshot keys").font(.title2.bold())
      Text("In Keyboard Shortcuts, choose Screenshots, then untick its boxes. Snapnote moves on as soon as they are off.")
        .fixedSize(horizontal: false, vertical: true)
      HStack {
        ProgressView().controlSize(.small)
        Text("Waiting for you to untick them…").foregroundStyle(.secondary)
        Spacer()
        Button("Open Keyboard Shortcuts") { SystemScreenshotKeys.openSettings() }
          .buttonStyle(.link)
      }
      HStack {
        Spacer()
        Button("Use \(key(.captureArea, in: .fallback)) instead") { choose(.useFallback) }
      }
    }
  }

  private var keysFreed: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Your screenshot keys now open Snapnote").font(.title2.bold())
      Text("Press \(key(.captureArea)) to capture an area, or \(key(.captureFullScreen)) for the full screen.")
      continueButton
    }
  }

  private var screenRecording: some View {
    permissionStep(
      .screenRecording, title: "Allow Screen Recording",
      why: "Snapnote needs it to take the screenshot. Nothing leaves your Mac.",
      skip: "Later")
  }

  private var accessibility: some View {
    permissionStep(
      .accessibility, title: "Allow Accessibility (optional)",
      why: "With it, Snapnote snaps to the buttons, cards and panels inside a window. Without it, Snapnote snaps to whole windows and to shapes on the screen.",
      skip: "Skip")
  }

  private func permissionStep(_ permission: Permission, title: String, why: String, skip: String) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(title).font(.title2.bold())
      Text(why).fixedSize(horizontal: false, vertical: true)
      if status.granted.contains(permission) {
        Label("Allowed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        continueButton
      } else {
        HStack {
          Button("Open System Settings") { permission.openSettings() }
            .buttonStyle(.link)
          Spacer()
          Button(skip) { send(.next) }
          Button("Allow") { permission.request() }
            .keyboardShortcut(.defaultAction)
        }
      }
    }
  }

  private var continueButton: some View {
    HStack {
      Spacer()
      Button("Continue") { send(.next) }.keyboardShortcut(.defaultAction)
    }
  }

  private func choose(_ event: OnboardingEvent) {
    store.settings = OnboardingFlow.settings(after: event, store.settings)
    if event == .useScreenshotKeys, status.systemKeysOn { SystemScreenshotKeys.openSettings() }
    send(event)
  }

  private func send(_ event: OnboardingEvent) {
    status.refresh()
    step = OnboardingFlow.next(from: step, on: event, systemKeysOn: status.systemKeysOn, granted: status.granted)
  }
}
