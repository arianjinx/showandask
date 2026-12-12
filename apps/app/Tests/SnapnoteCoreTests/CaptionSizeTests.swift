import SnapnoteCore
import Testing

@Suite struct CaptionSize {
  @Test func scalesWithWidthAndNeverBelow12() {
    #expect(CaptionMetrics.fontPixels(imageWidth: 100) == 12)
    #expect(CaptionMetrics.fontPixels(imageWidth: 857) == 12)
    #expect(abs(CaptionMetrics.fontPixels(imageWidth: 2000) - 28) < 1e-9)
    #expect(abs(CaptionMetrics.fontPixels(imageWidth: 12288) - 172.032) < 1e-9)
    #expect(CaptionMetrics.fontPixels(imageWidth: 4000) > CaptionMetrics.fontPixels(imageWidth: 3000))
  }
}
