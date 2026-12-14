import ShowAndAskCore
import Testing

@Suite struct Crop {
  let display = Rect(x: 0, y: 0, width: 1440, height: 900)

  @Test func paddingGrowsEverySideAndClampsToTheDisplay() {
    let card = Rect(x: 200, y: 200, width: 300, height: 200)
    #expect(ShowAndAskCore.Crop.padded(card, padding: 16, display: display) == Rect(x: 184, y: 184, width: 332, height: 232))

    let nearCorner = Rect(x: 4, y: 850, width: 100, height: 40)
    #expect(ShowAndAskCore.Crop.padded(nearCorner, padding: 16, display: display) == Rect(x: 0, y: 834, width: 120, height: 66))
  }

  @Test func aTightCropIsTheFrameClampedToTheDisplay() {
    let card = Rect(x: 200, y: 200, width: 300, height: 200)
    #expect(ShowAndAskCore.Crop.tight(card, display: display) == card)

    let pastTheEdge = Rect(x: 1400, y: -10, width: 100, height: 50)
    #expect(ShowAndAskCore.Crop.tight(pastTheEdge, display: display) == Rect(x: 1400, y: 0, width: 40, height: 40))
  }
}
