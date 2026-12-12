import CoreGraphics
import Foundation

/// How long the thumbnail stays: `lifetime` of time not hovered. OUT-3.
struct ThumbnailClock: Equatable {
  static let lifetime: TimeInterval = 6

  private(set) var remaining = ThumbnailClock.lifetime
  private(set) var runningSince: Date?

  init(startingAt now: Date) { runningSince = now }

  /// The moment it should hide, or nil while paused.
  var deadline: Date? { runningSince.map { $0.addingTimeInterval(remaining) } }

  func isExpired(at now: Date) -> Bool { left(at: now) <= 0 }

  func left(at now: Date) -> TimeInterval {
    guard let runningSince else { return remaining }
    return remaining - now.timeIntervalSince(runningSince)
  }

  mutating func pause(at now: Date) {
    guard runningSince != nil else { return }
    remaining = max(0, left(at: now))
    runningSince = nil
  }

  mutating func resume(at now: Date) {
    guard runningSince == nil else { return }
    runningSince = now
  }
}

/// What a press-and-move on the thumbnail turns into. OUT-3: left dismisses, any other way drags the file.
enum ThumbnailGesture: Equatable {
  case undecided, dismiss, dragFile

  static let slop: CGFloat = 6
  /// How far left a drag or swipe must travel to dismiss rather than spring back.
  static let dismissDistance: CGFloat = 40

  /// `dx` and `dy` are the travel since the press, in points; negative `dx` is leftward.
  static func classify(dx: CGFloat, dy: CGFloat) -> ThumbnailGesture {
    guard max(abs(dx), abs(dy)) >= slop else { return .undecided }
    return dx < 0 && abs(dx) > abs(dy) ? .dismiss : .dragFile
  }

  /// Whether a leftward drag or swipe has gone far enough to dismiss when released.
  static func dismisses(dx: CGFloat) -> Bool { dx <= -dismissDistance }
}

/// Where the thumbnail sits: bottom-left of the display's visible frame, inset by a margin. AppKit coordinates.
enum ThumbnailPlacement {
  static let margin: CGFloat = 20
  static let maxSide: CGFloat = 180

  static func size(forImage image: CGSize) -> CGSize {
    guard image.width > 0, image.height > 0 else { return CGSize(width: maxSide, height: maxSide) }
    let scale = min(maxSide / image.width, maxSide / image.height, 1)
    return CGSize(width: (image.width * scale).rounded(), height: (image.height * scale).rounded())
  }

  static func frame(size: CGSize, in visible: CGRect) -> CGRect {
    CGRect(origin: CGPoint(x: visible.minX + margin, y: visible.minY + margin), size: size)
  }
}
