import Foundation
import Testing

@testable import ShowAndAskMac

@Suite struct Permissions {
  @Test func eachPermissionOpensItsPrivacyPane() {
    #expect(Permission.screenRecording.settingsURL?.absoluteString
      == "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_ScreenCapture")
    #expect(Permission.accessibility.settingsURL?.absoluteString
      == "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility")
  }
}
