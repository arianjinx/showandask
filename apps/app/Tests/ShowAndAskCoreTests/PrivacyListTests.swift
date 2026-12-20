import Foundation
import ShowAndAskCore
import Testing

private func macOS(_ major: Int, _ minor: Int) -> OperatingSystemVersion {
  OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)
}

@Test(arguments: [
  (26, 4, "Accessibility"), (27, 0, "Device Control and Data Access"), (27, 2, "Device Control and Data Access"),
  (27, 3, "System & App Protection Override"), (28, 0, "System & App Protection Override"),
])
func `the Accessibility list takes the name its macOS shows`(major: Int, minor: Int, name: String) {
  #expect(PrivacyList.accessibility.name(macOS: macOS(major, minor)) == name)
}

@Test(arguments: [(26, 0), (27, 3)])
func `Screen Recording keeps its full name on every supported macOS`(major: Int, minor: Int) {
  #expect(PrivacyList.screenRecording.name(macOS: macOS(major, minor)) == "Screen & System Audio Recording")
}
