import CoreGraphics
import Testing

@testable import ShowAndAskMac

@Suite struct ScreenTintRule {
  let display = CGRect(x: 0, y: 0, width: 1920, height: 1080)

  @Test func aDimmerAboveTheWindowsIsATint() {
    #expect(ScreenTint.isTint(layer: 1001, frame: display, on: display))
  }

  @Test func normalWindowsAndTheMenuBarAreNot() {
    #expect(!ScreenTint.isTint(layer: 0, frame: display, on: display))
    #expect(!ScreenTint.isTint(layer: 24, frame: CGRect(x: 0, y: 0, width: 1920, height: 30), on: display))
  }

  @Test func aTintOnAnotherDisplayDoesNotCount() {
    #expect(!ScreenTint.isTint(layer: 1001, frame: CGRect(x: 1920, y: 0, width: 1920, height: 1080), on: display))
  }
}

@Suite struct OwnWindowRule {
  @Test func theMenuBarIconAndNormalWindowsShowInAShot() {
    #expect(OwnWindows.showsInCapture(layer: 0))
    #expect(OwnWindows.showsInCapture(layer: 25))
  }

  @Test func theOverlayThumbnailAndMenusStayOut() {
    #expect(!OwnWindows.showsInCapture(layer: 3))
    #expect(!OwnWindows.showsInCapture(layer: 101))
    #expect(!OwnWindows.showsInCapture(layer: Int(CGWindowLevelForKey(.assistiveTechHighWindow))))
  }
}
