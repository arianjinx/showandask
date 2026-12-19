import ShowAndAskCore
import Testing

@Test(arguments: [(26, "Accessibility"), (27, "Device Control and Data Access"), (28, "Device Control and Data Access")])
func `the Accessibility list takes the name its macOS shows`(major: Int, name: String) {
  #expect(PrivacyList.accessibility.name(macOSMajor: major) == name)
}

@Test(arguments: [26, 27])
func `Screen Recording keeps its full name on every supported macOS`(major: Int) {
  #expect(PrivacyList.screenRecording.name(macOSMajor: major) == "Screen & System Audio Recording")
}
