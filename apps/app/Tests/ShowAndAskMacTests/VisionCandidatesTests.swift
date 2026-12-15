import CoreGraphics
import ShowAndAskCore
import ShowAndAskMac
import Testing

struct VisionRectangles {
  @Test func normalizedBottomLeftBoxesBecomeTopLeftPoints() {
    let bounds = Rect(x: 0, y: 0, width: 1000, height: 500)
    let frame = VisionCandidates.frame(normalized: CGRect(x: 0.125, y: 0.25, width: 0.25, height: 0.5), in: bounds)
    #expect(frame == Rect(x: 125, y: 125, width: 250, height: 250))
  }

  @Test func boxesAreCutToTheDisplayAndNumberedInOrder() {
    let display = DisplayInfo(id: 1, quartzFrame: CGRect(x: 0, y: 0, width: 1000, height: 500), scale: 2)
    let boxes = [CGRect(x: 0.9, y: 0, width: 0.2, height: 0.5), CGRect(x: 2, y: 2, width: 0.1, height: 0.1), CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5)]
    let candidates = VisionCandidates.candidates(normalized: boxes, display: display, firstID: 7)
    #expect(candidates.map(\.id) == [7, 8])
    #expect(candidates.map(\.frame) == [Rect(x: 900, y: 250, width: 100, height: 250), Rect(x: 0, y: 0, width: 500, height: 250)])
    #expect(candidates.allSatisfy { $0.source == .vision })
  }

  @Test func findsAWhiteCardOnAGrayBackground() async throws {
    let size = (width: 800, height: 600)
    let card = Rect(x: 200, y: 150, width: 360, height: 220)
    let image = try #require(Self.drawCard(card, canvasWidth: size.width, canvasHeight: size.height))
    let display = DisplayInfo(id: 1, quartzFrame: CGRect(x: 0, y: 0, width: size.width, height: size.height), scale: 1)
    let candidates = await VisionCandidates.rectangles(in: FrozenDisplay(info: display, image: image), firstID: 0)
    let tolerance = 6.0
    let match = candidates.first { candidate in
      abs(candidate.frame.minX - card.minX) < tolerance && abs(candidate.frame.minY - card.minY) < tolerance
        && abs(candidate.frame.maxX - card.maxX) < tolerance && abs(candidate.frame.maxY - card.maxY) < tolerance
    }
    #expect(match != nil, "no candidate near \(card) in \(candidates.map(\.frame))")
  }

  private static func drawCard(_ card: Rect, canvasWidth: Int, canvasHeight: Int) -> CGImage? {
    guard let space = CGColorSpace(name: CGColorSpace.sRGB), let context = CGContext(
      data: nil, width: canvasWidth, height: canvasHeight, bitsPerComponent: 8, bytesPerRow: 0,
      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    context.setFillColor(gray: 0.45, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight))
    context.setFillColor(gray: 1, alpha: 1)
    context.fill(CGRect(x: card.minX, y: Double(canvasHeight) - card.maxY, width: card.width, height: card.height))
    return context.makeImage()
  }
}
