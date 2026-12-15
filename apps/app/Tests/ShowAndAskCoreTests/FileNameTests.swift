import Foundation
import ShowAndAskCore
import Testing

struct FileName {
  @Test func matchesTheSpec() throws {
    let utc = try #require(TimeZone(identifier: "UTC"))
    var parts = DateComponents()
    parts.year = 2026
    parts.month = 12
    parts.day = 2
    parts.hour = 8
    parts.minute = 5
    parts.second = 9
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = utc
    let date = try #require(calendar.date(from: parts))
    #expect(ShotFileName.make(for: date, timeZone: utc) == "ShowAndAsk 2026-12-02 at 08.05.09.png")
    parts.hour = 18
    let evening = try #require(calendar.date(from: parts))
    #expect(ShotFileName.make(for: evening, timeZone: utc) == "ShowAndAsk 2026-12-02 at 18.05.09.png")
    #expect(ShotFileName.make(for: date, timeZone: utc, number: 2) == "ShowAndAsk 2026-12-02 at 08.05.09 2.png")
  }
}
