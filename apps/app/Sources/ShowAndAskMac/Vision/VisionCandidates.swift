import CoreGraphics
import Foundation
import ShowAndAskCore
import Vision

/// Rectangles Vision finds on a frozen display, as candidates in display-local points. CAP-3.
public enum VisionCandidates {
  public static let maximumObservations = 50
  public static let minimumConfidence: Float = 0.5
  public static let minimumSize: Float = 0.02
  public static let minimumAspectRatio: Float = 0.05
  public static let quadratureToleranceDegrees: Float = 10
  public static let name = "Rectangle"

  @concurrent public static func rectangles(in frozen: FrozenDisplay, firstID: Int) async -> [Candidate] {
    let signpost = Signposts.begin(.visionDetect)
    defer { Signposts.end(.visionDetect, signpost) }
    var request = DetectRectanglesRequest()
    request.maximumObservations = maximumObservations
    request.minimumConfidence = minimumConfidence
    request.minimumSize = minimumSize
    request.minimumAspectRatio = minimumAspectRatio
    request.maximumAspectRatio = 1
    request.quadratureToleranceDegrees = quadratureToleranceDegrees
    guard let observations = try? await request.perform(on: frozen.image) else { return [] }
    return candidates(normalized: observations.map(\.boundingBox.cgRect), display: frozen.info, firstID: firstID)
  }

  /// Vision boxes, normalized with a bottom-left origin, as display-local candidates in Vision's order.
  public static func candidates(normalized boxes: [CGRect], display: DisplayInfo, firstID: Int) -> [Candidate] {
    boxes
      .compactMap { frame(normalized: $0, in: display.localBounds) }
      .enumerated()
      .map { index, frame in Candidate(id: firstID + index, frame: frame, source: .vision, name: name) }
  }

  /// A normalized, bottom-left-origin box in the points of `bounds`, top-left origin, cut to `bounds`.
  public static func frame(normalized box: CGRect, in bounds: Rect) -> Rect? {
    let flipped = Rect(
      x: box.minX * bounds.width,
      y: (1 - box.maxY) * bounds.height,
      width: box.width * bounds.width,
      height: box.height * bounds.height
    )
    return flipped.intersection(bounds)
  }
}
