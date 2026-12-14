import Foundation
import Testing

@testable import ShowAndAskMac

@Suite struct DeadlineSuite {
  @Test func workThatIgnoresTheCancelTimesOutOnTime() async {
    let start = ContinuousClock.now
    await #expect(throws: CaptureError.timedOut) {
      try await withDeadline(.milliseconds(50)) { () async throws -> Int in
        await Task.detached { try? await Task.sleep(for: .seconds(3)) }.value
        return 1
      }
    }
    #expect(ContinuousClock.now - start < .seconds(1))
  }

  @Test func workThatAnswersInTimeReturnsItsValue() async throws {
    #expect(try await withDeadline(.seconds(5)) { 7 } == 7)
  }
}
