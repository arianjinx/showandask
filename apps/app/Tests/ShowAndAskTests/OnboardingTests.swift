import ShowAndAskCore
import ShowAndAskMac
import Testing

@testable import ShowAndAsk

@MainActor
@Suite struct OnboardingSteps {
  static func next(
    _ step: OnboardingStep, _ event: OnboardingEvent, systemKeysOn: Bool = true, granted: Set<Permission> = []
  ) -> OnboardingStep {
    OnboardingFlow.next(from: step, on: event, systemKeysOn: systemKeysOn, granted: granted)
  }

  @Test func takeoverWaitsForTheSystemKeysThenConfirms() {
    #expect(Self.next(.keys, .useScreenshotKeys) == .freeingKeys)
    #expect(Self.next(.freeingKeys, .systemKeysChanged, systemKeysOn: true) == .freeingKeys)
    #expect(Self.next(.freeingKeys, .systemKeysChanged, systemKeysOn: false) == .keysFreed)
    #expect(Self.next(.keys, .useScreenshotKeys, systemKeysOn: false) == .keysFreed)
  }

  @Test func permissionsFollowTheKeysScreenRecordingFirst() {
    #expect(Self.next(.keysFreed, .next) == .screenRecording)
    #expect(Self.next(.screenRecording, .next) == .accessibility)
    #expect(Self.next(.accessibility, .next) == .finished)
    #expect(Self.next(.keysFreed, .next, granted: [.screenRecording]) == .accessibility)
    #expect(Self.next(.keys, .useFallback, granted: Set(Permission.allCases)) == .finished)
    #expect(Self.next(.screenRecording, .next, granted: [.accessibility]) == .finished)
  }

  @Test func notNowKeepsTheFallbackAndSkipsTheKeysStep() {
    #expect(Self.next(.keys, .useFallback) == .screenRecording)
    #expect(Self.next(.freeingKeys, .useFallback) == .screenRecording)
    let fallback = OnboardingFlow.settings(after: .useFallback, KeySet.choosing(systemKeys: true, in: AppSettings()))
    #expect(!fallback.useSystemKeys && fallback.shortcuts == .fallback)
    let takeover = OnboardingFlow.settings(after: .useScreenshotKeys, AppSettings())
    #expect(takeover.useSystemKeys && takeover.shortcuts == .takeover)
  }

  @Test func unrelatedEventsLeaveTheStepAlone() {
    #expect(Self.next(.keys, .next) == .keys)
    #expect(Self.next(.screenRecording, .systemKeysChanged, systemKeysOn: false) == .screenRecording)
  }
}
