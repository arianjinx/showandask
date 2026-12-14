import CoreGraphics
import ShowAndAskCore
import ShowAndAskMac
import Testing

@Suite struct DisplaySpace {
  @Test func quartzFramesBecomeDisplayLocal() {
    let info = DisplayInfo(id: 2, quartzFrame: CGRect(x: 1512, y: -200, width: 1920, height: 1080), scale: 1)
    #expect(info.local(CGRect(x: 1600, y: -100, width: 50, height: 40)) == Rect(x: 88, y: 100, width: 50, height: 40))
  }
}

@Suite struct DisplayInfoPixels {
  @Test func aFullCaptureIsPointsTimesScale() {
    let info = DisplayInfo(id: 1, quartzFrame: CGRect(x: 0, y: 0, width: 1512, height: 982), scale: 2)
    #expect(info.pixelSize == (width: 3024, height: 1964))
  }

  @Test func clippingDropsRectanglesOnOtherDisplays() {
    let info = DisplayInfo(id: 2, quartzFrame: CGRect(x: 1512, y: 0, width: 1920, height: 1080), scale: 1)
    #expect(info.clippedLocal(CGRect(x: 0, y: 0, width: 500, height: 500)) == nil)
    #expect(info.clippedLocal(CGRect(x: 1400, y: 1000, width: 300, height: 300)) == Rect(x: 0, y: 1000, width: 188, height: 80))
  }

  @Test func everyActiveDisplayHasAFrameAndAScale() {
    for display in ScreenCapture.displays() {
      #expect(!display.localBounds.isEmpty)
      #expect(display.scale >= 1)
    }
  }
}
