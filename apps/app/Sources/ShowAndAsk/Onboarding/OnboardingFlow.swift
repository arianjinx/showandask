import ShowAndAskCore
import ShowAndAskMac

/// The steps of first launch. ONB-1 to ONB-5.
enum OnboardingStep: Hashable {
  /// Use your screenshot keys for ShowAndAsk? ONB-1.
  case keys
  /// System Settings is open; waiting for the Screenshots boxes to be unticked. ONB-2.
  case freeingKeys
  /// The keys are free and registered. ONB-2.
  case keysFreed
  case screenRecording
  case accessibility
  case finished
}

enum OnboardingEvent: Hashable {
  case useScreenshotKeys
  /// Not now, use ⌘⇧2; also offered while waiting for the keys. ONB-4.
  case useFallback
  case systemKeysChanged
  case next
}

/// The first-launch state machine: a step and what moves it on. Pure, so it is tested without a window.
enum OnboardingFlow {
  static func next(
    from step: OnboardingStep, on event: OnboardingEvent, systemKeysOn: Bool, granted: Set<Permission>
  ) -> OnboardingStep {
    switch (step, event) {
    case (.keys, .useScreenshotKeys): systemKeysOn ? .freeingKeys : .keysFreed
    case (.keys, .useFallback), (.freeingKeys, .useFallback): permissionStep(granted)
    case (.freeingKeys, .systemKeysChanged): systemKeysOn ? .freeingKeys : .keysFreed
    case (.keysFreed, .next): permissionStep(granted)
    case (.screenRecording, .next): granted.contains(.accessibility) ? .finished : .accessibility
    case (.accessibility, .next): .finished
    default: step
    }
  }

  /// The first permission still missing, Screen Recording before Accessibility. ONB-3.
  static func permissionStep(_ granted: Set<Permission>) -> OnboardingStep {
    if !granted.contains(.screenRecording) { return .screenRecording }
    if !granted.contains(.accessibility) { return .accessibility }
    return .finished
  }

  /// The settings a key choice writes: takeover or the fallback set. ONB-2, ONB-4.
  static func settings(after event: OnboardingEvent, _ settings: AppSettings) -> AppSettings {
    switch event {
    case .useScreenshotKeys: KeySet.choosing(systemKeys: true, in: settings)
    case .useFallback: KeySet.choosing(systemKeys: false, in: settings)
    case .systemKeysChanged, .next: settings
    }
  }
}
