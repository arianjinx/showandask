import ShowAndAskCore
import Testing

@testable import ShowAndAsk

@MainActor
struct OnboardingSteps {
  static func next(_ step: OnboardingStep, _ event: OnboardingEvent, systemKeysOn: Bool = true) -> OnboardingStep {
    OnboardingFlow.next(from: step, on: event, systemKeysOn: systemKeysOn)
  }

  @Test func takeoverWaitsForTheSystemKeysThenConfirms() {
    #expect(Self.next(.keys, .useScreenshotKeys) == .freeingKeys)
    #expect(Self.next(.freeingKeys, .systemKeysChanged, systemKeysOn: true) == .freeingKeys)
    #expect(Self.next(.freeingKeys, .systemKeysChanged, systemKeysOn: false) == .ready)
    #expect(Self.next(.keys, .useScreenshotKeys, systemKeysOn: false) == .ready)
  }

  @Test func firstLaunchAsksForNoPermission() {
    for start in [OnboardingStep.keys, .freeingKeys] {
      var step = start
      for event in [OnboardingEvent.useFallback, .next] { step = Self.next(step, event) }
      #expect(step == .finished)
    }
    #expect(Self.next(.ready, .next) == .finished)
  }

  @Test func notNowKeepsTheFallbackAndSkipsTheKeysStep() {
    #expect(Self.next(.keys, .useFallback) == .ready)
    #expect(Self.next(.freeingKeys, .useFallback) == .ready)
    let fallback = OnboardingFlow.settings(after: .useFallback, KeySet.choosing(systemKeys: true, in: AppSettings()))
    #expect(fallback.useSystemKeys == false && fallback.shortcuts == .fallback)
    let takeover = OnboardingFlow.settings(after: .useScreenshotKeys, AppSettings())
    #expect(takeover.useSystemKeys && takeover.shortcuts == .takeover)
  }

  @Test func unrelatedEventsLeaveTheStepAlone() {
    #expect(Self.next(.keys, .next) == .keys)
    #expect(Self.next(.ready, .systemKeysChanged, systemKeysOn: false) == .ready)
  }
}
