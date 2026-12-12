import Foundation
import Testing

@testable import SnapnoteMac

@Suite struct Permissions {
  @Test func eachPermissionOpensItsPrivacyPane() {
    #expect(Permission.screenRecording.settingsURL?.absoluteString
      == "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_ScreenCapture")
    #expect(Permission.accessibility.settingsURL?.absoluteString
      == "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility")
  }
}
