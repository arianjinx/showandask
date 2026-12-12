import Foundation
import Testing

@testable import SnapnoteMac

@Suite struct SystemKeys {
  private func entry(_ enabled: Int) -> [String: Any] {
    ["enabled": NSNumber(value: enabled), "value": ["parameters": [52, 21, 1_179_648], "type": "standard"]]
  }

  @Test func everyScreenshotKeyOffMeansFree() {
    let hotKeys: [String: Any] = ["28": entry(0), "29": entry(0), "30": entry(0), "31": entry(0), "184": entry(0), "64": entry(1)]
    #expect(!SystemScreenshotKeys.anyEnabled(in: hotKeys))
  }

  @Test func oneKeyStillOnCounts() {
    let hotKeys: [String: Any] = ["28": entry(0), "29": entry(0), "30": entry(1), "31": entry(0), "184": entry(0)]
    #expect(SystemScreenshotKeys.anyEnabled(in: hotKeys))
  }

  @Test func aMissingIdIsTheMacOSDefaultOn() {
    let hotKeys: [String: Any] = ["28": entry(0), "29": entry(0), "30": entry(0), "31": entry(0)]
    #expect(SystemScreenshotKeys.anyEnabled(in: hotKeys))
    #expect(SystemScreenshotKeys.anyEnabled(in: nil))
    #expect(SystemScreenshotKeys.anyEnabled(in: [:]))
  }
}
