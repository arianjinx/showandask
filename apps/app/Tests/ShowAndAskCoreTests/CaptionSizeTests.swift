import ShowAndAskCore
import Testing

@Suite struct CaptionSize {
  @Test func scalesWithWidthAndNeverBelow12() {
    #expect(CaptionMetrics.fontPixels(imageWidth: 100, scale: 1) == 13)
    #expect(CaptionMetrics.fontPixels(imageWidth: 857, scale: 1) == 13)
    #expect(CaptionMetrics.fontPixels(imageWidth: 600, scale: 2) == 26)
    #expect(abs(CaptionMetrics.fontPixels(imageWidth: 2000, scale: 1) - 28) < 1e-9)
    #expect(abs(CaptionMetrics.fontPixels(imageWidth: 12288, scale: 2) - 172.032) < 1e-9)
    #expect(CaptionMetrics.fontPixels(imageWidth: 4000, scale: 2) > CaptionMetrics.fontPixels(imageWidth: 3000, scale: 2))
  }
}
