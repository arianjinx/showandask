import ShowAndAskCore

/// The steps of first launch. ONB-1, ONB-2, ONB-4, ONB-5. No step asks for a permission: each one is
/// asked for the first time a feature needs it.
enum OnboardingStep: Hashable {
  /// Use your screenshot keys for ShowAndAsk? ONB-1.
  case keys
  /// System Settings is open; waiting for the Screenshots boxes to be unticked. ONB-2.
  case freeingKeys
  /// The keys are chosen: which one to press, and how permissions work.
  case ready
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
  static func next(from step: OnboardingStep, on event: OnboardingEvent, systemKeysOn: Bool) -> OnboardingStep {
    switch (step, event) {
    case (.keys, .useScreenshotKeys): systemKeysOn ? .freeingKeys : .ready
    case (.keys, .useFallback), (.freeingKeys, .useFallback): .ready
    case (.freeingKeys, .systemKeysChanged): systemKeysOn ? .freeingKeys : .ready
    case (.ready, .next): .finished
    default: step
    }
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
