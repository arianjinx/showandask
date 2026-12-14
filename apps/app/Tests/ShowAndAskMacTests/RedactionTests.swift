import CoreGraphics
import ShowAndAskCore
import ShowAndAskMac
import Testing

@Suite struct Redaction {
  @Test func noOriginalPixelsRemain() throws {
    let frozen = RenderTestImages.noisyDisplay(width: 400, height: 300, scale: 2)
    let selection = Rect(x: 20, y: 20, width: 150, height: 100)
    let redacted = Rect(x: 40, y: 40, width: 60, height: 40)
    let shot = Shot(
      displayID: 1, scale: 2, selection: selection,
      annotations: [
        Annotation(id: 1, shape: .redact(redacted), color: .red)
      ])
    let output = PixelImage(try #require(ShotRenderer.render(shot, from: frozen, options: RenderOptions(exportScale: 2, caption: false))))
    let source = PixelImage(frozen.image)

    let left = Int((redacted.minX - selection.minX) * 2), top = Int((redacted.minY - selection.minY) * 2)
    var survivors = 0
    for y in top..<top + Int(redacted.height * 2) {
      for x in left..<left + Int(redacted.width * 2) where output.rgb(x, y) == source.rgb(x + 40, y + 40) {
        survivors += 1
      }
    }
    #expect(survivors == 0)

    let untouched = (0..<output.height).filter { output.rgb(5, $0) == source.rgb(45, $0 + 40) }.count
    #expect(untouched == output.height, "pixels outside the redaction keep the source, so the check above can see survivors")
  }

  @Test func rearrangingWhatLiesUnderARedactionLeavesTheExportUnchanged() throws {
    let source = PixelImage(RenderTestImages.noisyDisplay(width: 400, height: 300, scale: 2).image)
    var mirrored = source.bytes
    for y in 80..<160 {
      for x in 80..<200 {
        let from = (y * source.width + (279 - x)) * 4, to = (y * source.width + x) * 4
        mirrored.replaceSubrange(to..<to + 4, with: source.bytes[from..<from + 4])
      }
    }
    #expect(mirrored != source.bytes)
    let shot = Shot(
      displayID: 1, scale: 2, selection: Rect(x: 20, y: 20, width: 150, height: 100),
      annotations: [Annotation(id: 1, shape: .redact(Rect(x: 40, y: 40, width: 60, height: 40)), color: .red)])
    let options = RenderOptions(exportScale: 2, caption: false)
    let exports = try [source, PixelImage(width: source.width, height: source.height, bytes: mirrored)].map { image in
      PixelImage(try #require(ShotRenderer.render(shot, from: RenderTestImages.display(image.cgImage(), scale: 2), options: options)))
    }
    let identical = exports[0].bytes == exports[1].bytes
    #expect(identical, "a mosaic built from block averages keeps enough to rebuild text under it")
  }
}
