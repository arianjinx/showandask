import CoreGraphics
import ShowAndAskCore
import ShowAndAskMac
import Testing

@Suite struct Export {
  @Test func twoXIsTwiceThePointSize() throws {
    let selection = Rect(x: 10, y: 12, width: 260, height: 140)
    for displayScale in [1.0, 2.0] {
      let frozen = RenderTestImages.flatDisplay(width: Int(400 * displayScale), height: Int(300 * displayScale), scale: displayScale)
      let shot = Shot(displayID: 1, scale: displayScale, selection: selection)
      let twoX = try #require(ShotRenderer.render(shot, from: frozen, options: RenderOptions(exportScale: 2, caption: false)))
      let oneX = try #require(ShotRenderer.render(shot, from: frozen, options: RenderOptions(exportScale: 1, caption: false)))
      #expect((twoX.width, twoX.height) == (520, 280))
      #expect((oneX.width, oneX.height) == (260, 140))
    }
  }

  @Test func pngRoundTripsTheImage() throws {
    let frozen = RenderTestImages.noisyDisplay(width: 64, height: 48, scale: 2)
    let shot = Shot(displayID: 1, scale: 2, selection: Rect(x: 0, y: 0, width: 32, height: 24))
    let image = try #require(ShotRenderer.render(shot, from: frozen, options: RenderOptions(exportScale: 2, caption: false)))
    let png = try #require(ShotRenderer.png(image))
    let decoded = try #require(PixelImage(png: png))
    #expect(decoded.bytes == PixelImage(image).bytes)
    #expect(decoded.bytes == PixelImage(frozen.image).bytes)
  }
}
