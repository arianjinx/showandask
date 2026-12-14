import ShowAndAskCore
import Testing

@Suite struct CopiedImageLayout {
  static let display = Rect(x: 0, y: 0, width: 1440, height: 900)

  @Test func aSmallImageKeepsOnePixelPerPixelAndSitsInTheMiddle() {
    let placed = ShowAndAskCore.CopiedImageLayout.place(pixelWidth: 800, pixelHeight: 601, in: Self.display, grid: PixelGrid(scale: 2))
    #expect(placed.width == 400 && placed.height == 300.5)
    #expect(placed.minX == 520 && placed.minY == 300)
  }

  @Test func aLargeImageShrinksToFitInsideTheMarginAndKeepsItsShape() {
    let placed = ShowAndAskCore.CopiedImageLayout.place(pixelWidth: 6000, pixelHeight: 3000, in: Self.display, grid: PixelGrid(scale: 1))
    #expect(placed == Rect(x: 48, y: 114, width: 1344, height: 672))
    let tall = ShowAndAskCore.CopiedImageLayout.place(pixelWidth: 1000, pixelHeight: 4000, in: Self.display, grid: PixelGrid(scale: 1))
    #expect(tall == Rect(x: 620, y: 48, width: 201, height: 804))
  }
}
