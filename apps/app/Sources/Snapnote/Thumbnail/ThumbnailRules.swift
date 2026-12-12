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

/// Where the thumbnail card sits and how it is laid out: bottom-left of the display's visible frame,
/// inset by a margin. The card holds the picture, the copied line and the Edit row. AppKit coordinates
/// for `frame`; `layout` uses a top-left origin.
enum ThumbnailPlacement {
  static let margin: CGFloat = 20
  static let maxPicture = CGSize(width: 240, height: 160)
  static let padding: CGFloat = 8
  static let minimumCardWidth: CGFloat = 256
  static let copiedHeight: CGFloat = 20
  static let rowHeight: CGFloat = 26
  static let gap: CGFloat = 6

  static func size(forImage image: CGSize) -> CGSize {
    guard image.width > 0, image.height > 0 else { return maxPicture }
    let scale = min(maxPicture.width / image.width, maxPicture.height / image.height, 1)
    return CGSize(width: (image.width * scale).rounded(), height: (image.height * scale).rounded())
  }

  /// The card's size and where each part sits, measured from the card's top left.
  static func layout(forImage image: CGSize) -> (card: CGSize, picture: CGRect, copied: CGRect, row: CGRect) {
    let picture = size(forImage: image)
    let width = max(minimumCardWidth, picture.width + 2 * padding)
    let pictureFrame = CGRect(x: ((width - picture.width) / 2).rounded(), y: padding, width: picture.width, height: picture.height)
    let copied = CGRect(x: padding + 2, y: pictureFrame.maxY + gap, width: width - 2 * padding - 4, height: copiedHeight)
    let row = CGRect(x: padding, y: copied.maxY + gap, width: width - 2 * padding, height: rowHeight)
    return (CGSize(width: width, height: row.maxY + padding), pictureFrame, copied, row)
  }

  static func frame(size: CGSize, in visible: CGRect) -> CGRect {
    CGRect(origin: CGPoint(x: visible.minX + margin, y: visible.minY + margin), size: size)
  }
}
