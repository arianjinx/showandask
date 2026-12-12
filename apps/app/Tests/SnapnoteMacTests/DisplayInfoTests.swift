import CoreGraphics
import SnapnoteCore
import SnapnoteMac
import Testing

@Suite struct DisplaySpace {
  @Test func quartzFramesBecomeDisplayLocal() {
    let info = DisplayInfo(id: 2, quartzFrame: CGRect(x: 1512, y: -200, width: 1920, height: 1080), scale: 1)
    #expect(info.local(CGRect(x: 1600, y: -100, width: 50, height: 40)) == Rect(x: 88, y: 100, width: 50, height: 40))
  }
}
