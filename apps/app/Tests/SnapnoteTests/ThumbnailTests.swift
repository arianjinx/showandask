import CoreGraphics
import Foundation
import Testing

@testable import Snapnote

@MainActor
@Suite struct ThumbnailTiming {
  static let start = Date(timeIntervalSinceReferenceDate: 0)

  @Test func hidesAfterSixSeconds() {
    let clock = ThumbnailClock(startingAt: Self.start)
    #expect(clock.deadline == Self.start.addingTimeInterval(6))
    #expect(!clock.isExpired(at: Self.start.addingTimeInterval(5.9)))
    #expect(clock.isExpired(at: Self.start.addingTimeInterval(6)))
  }

  @Test func hoverPausesTheTimer() {
    var clock = ThumbnailClock(startingAt: Self.start)
    clock.pause(at: Self.start.addingTimeInterval(2))
    #expect(clock.deadline == nil)
    #expect(!clock.isExpired(at: Self.start.addingTimeInterval(60)))
    clock.resume(at: Self.start.addingTimeInterval(60))
    #expect(clock.deadline == Self.start.addingTimeInterval(64))
    #expect(!clock.isExpired(at: Self.start.addingTimeInterval(63.9)))
    #expect(clock.isExpired(at: Self.start.addingTimeInterval(64)))
  }

  @Test func pausingTwiceKeepsTheFirstPause() {
    var clock = ThumbnailClock(startingAt: Self.start)
    clock.pause(at: Self.start.addingTimeInterval(1))
    clock.pause(at: Self.start.addingTimeInterval(3))
    #expect(clock.left(at: Self.start.addingTimeInterval(10)) == 5)
  }
}

@MainActor
@Suite struct ThumbnailGestures {
  @Test func leftDismissesAndAnyOtherWayDragsTheFile() {
    #expect(ThumbnailGesture.classify(dx: -3, dy: 2) == .undecided)
    #expect(ThumbnailGesture.classify(dx: -10, dy: 3) == .dismiss)
    #expect(ThumbnailGesture.classify(dx: 10, dy: 0) == .dragFile)
    #expect(ThumbnailGesture.classify(dx: -4, dy: 12) == .dragFile)
    #expect(ThumbnailGesture.dismisses(dx: -40))
    #expect(!ThumbnailGesture.dismisses(dx: -20))
  }

  @Test func sitsBottomLeftAndFitsTheBox() {
    let visible = CGRect(x: 100, y: 50, width: 1000, height: 800)
    let size = ThumbnailPlacement.size(forImage: CGSize(width: 900, height: 300))
    #expect(size == CGSize(width: 180, height: 60))
    #expect(ThumbnailPlacement.frame(size: size, in: visible).origin == CGPoint(x: 120, y: 70))
    #expect(ThumbnailPlacement.size(forImage: CGSize(width: 40, height: 30)) == CGSize(width: 40, height: 30))
  }
}
