import Foundation
import Testing

@testable import ShowAndAskMac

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

@Suite struct SystemKeysSwitch {
  @Test func turningOffFreesEveryKeyAndLeavesOthersAlone() {
    let other: [String: Any] = ["enabled": NSNumber(value: 1)]
    let next = SystemScreenshotKeys.setting(["64": other], enabled: false)
    #expect(!SystemScreenshotKeys.anyEnabled(in: next))
    #expect((next["64"] as? [String: Any])?["enabled"] as? NSNumber == 1)
  }

  @Test func aMissingEntryGetsTheMacOSDefaultKeys() {
    let next = SystemScreenshotKeys.setting(nil, enabled: false)
    let value = (next["30"] as? [String: Any])?["value"] as? [String: Any]
    #expect(value?["parameters"] as? [Int] == [52, 21, 1_179_648])
  }

  @Test func turningBackOnKeepsTheUsersOwnKeys() {
    let own: [String: Any] = ["enabled": NSNumber(value: 0), "value": ["parameters": [65535, 18, 1_179_648], "type": "standard"]]
    let next = SystemScreenshotKeys.setting(["30": own], enabled: true)
    let entry = next["30"] as? [String: Any]
    #expect(entry?["enabled"] as? NSNumber == 1)
    #expect((entry?["value"] as? [String: Any])?["parameters"] as? [Int] == [65535, 18, 1_179_648])
    #expect(SystemScreenshotKeys.anyEnabled(in: next))
  }
}

@Suite struct SystemKeysRestore {
  private func entry(_ enabled: Int) -> [String: Any] {
    ["enabled": NSNumber(value: enabled), "value": ["parameters": [52, 21, 1_179_648], "type": "standard"]]
  }

  @Test func turningBackOnLeavesAKeyTheUserHadOffStillOff() {
    let mine: [String: Any] = ["28": entry(1), "29": entry(1), "30": entry(1), "31": entry(0), "184": entry(1)]
    let before = SystemScreenshotKeys.flags(in: mine)
    let off = SystemScreenshotKeys.setting(mine, enabled: false)
    let back = SystemScreenshotKeys.setting(off, enabled: true, before: before)
    #expect(SystemScreenshotKeys.flags(in: back) == ["28": true, "29": true, "30": true, "31": false, "184": true])
  }

  @Test func withNothingSavedEveryKeyComesBackOn() {
    let off = SystemScreenshotKeys.setting(nil, enabled: false)
    let back = SystemScreenshotKeys.setting(off, enabled: true)
    #expect(SystemScreenshotKeys.flags(in: back).values.allSatisfy { $0 })
  }
}
