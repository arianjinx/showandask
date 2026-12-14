import Foundation
import ShowAndAskCore
import Testing

@Suite struct FileName {
  @Test func matchesTheSpec() {
    let utc = TimeZone(identifier: "UTC")!
    var parts = DateComponents()
    parts.year = 2026
    parts.month = 12
    parts.day = 2
    parts.hour = 8
    parts.minute = 5
    parts.second = 9
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = utc
    let date = calendar.date(from: parts)!
    #expect(ShotFileName.make(for: date, timeZone: utc) == "ShowAndAsk 2026-12-02 at 08.05.09.png")
    parts.hour = 18
    #expect(ShotFileName.make(for: calendar.date(from: parts)!, timeZone: utc) == "ShowAndAsk 2026-12-02 at 18.05.09.png")
    #expect(ShotFileName.make(for: date, timeZone: utc, number: 2) == "ShowAndAsk 2026-12-02 at 08.05.09 2.png")
  }
}
