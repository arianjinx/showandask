import CoreGraphics
import ShowAndAskCore
import ShowAndAskMac
import Testing

@Suite struct Caption {
  static let frozen = RenderTestImages.flatDisplay(width: 800, height: 600, scale: 2)
  static let selection = Rect(x: 50, y: 50, width: 200, height: 100)

  static func render(prompt: String, caption: Bool = true, annotations: [Annotation] = []) throws -> CGImage {
    let shot = Shot(displayID: 1, scale: 2, selection: selection, annotations: annotations, prompt: prompt)
    return try #require(ShotRenderer.render(shot, from: frozen, options: RenderOptions(exportScale: 2, caption: caption)))
  }

  @Test func aBarOnlyWithAPrompt() throws {
    #expect(try Self.render(prompt: "").height == 200)
    #expect(try Self.render(prompt: " \n\n").height == 200)
    #expect(try Self.render(prompt: "1. Make this bigger", caption: false).height == 200)

    let captioned = try Self.render(prompt: "1. Make this bigger")
    #expect(captioned.height > 200)
    #expect(captioned.width == 400)
    let bottom = PixelImage(captioned).rgb(2, captioned.height - 2)
    #expect(bottom.allSatisfy { $0 < 50 }, "the bar is dark")
  }

  @Test func aMarkerLineShowsTheMarkerColor() throws {
    let marker = Annotation(id: 1, shape: .marker(center: Point(x: 900, y: 900), number: 1), color: .blue)
    let image = PixelImage(try Self.render(prompt: "1. Make this bigger", annotations: [marker]))
    let blue = MarkPalette.cgColor(.blue).components!.map { UInt8(($0 * 255).rounded()) }
    let bluePixels = (200..<image.height).flatMap { y in (0..<image.width).map { (x: $0, y: y) } }
      .filter { zip(image.rgb($0.x, $0.y), blue).allSatisfy { abs(Int($0) - Int($1)) <= 3 } }
    #expect(bluePixels.count > 100)
  }

  @Test func longPromptsWrapAndGrowTheBar() throws {
    let shortBar = try Self.render(prompt: "Fix it").height - 200
    let longBar = try Self.render(prompt: String(repeating: "word ", count: 80)).height - 200
    #expect(longBar > shortBar * 2)
  }
}
