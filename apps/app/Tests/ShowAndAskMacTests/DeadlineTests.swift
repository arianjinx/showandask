import Foundation
import Testing

@testable import ShowAndAskMac

struct DeadlineSuite {
  @Test func workThatIgnoresTheCancelTimesOutOnTime() async {
    let start = ContinuousClock.now
    await #expect(throws: CaptureError.timedOut) {
      try await withDeadline(.milliseconds(50)) { () async throws -> Int in
        await withUnsafeContinuation { (_: UnsafeContinuation<Void, Never>) in }
        return 1
      }
    }
    #expect(ContinuousClock.now - start < .seconds(1))
  }

  @Test func workThatAnswersInTimeReturnsItsValue() async throws {
    #expect(try await withDeadline(.seconds(5)) { 7 } == 7)
  }
}
