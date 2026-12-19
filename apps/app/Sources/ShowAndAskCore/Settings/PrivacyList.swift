/// A list under System Settings › Privacy & Security, named the way the running macOS names it, so
/// every ask points at a name the person can find. ONB-3.
public enum PrivacyList: Sendable, CaseIterable {
  case screenRecording, accessibility

  /// macOS 27 renamed the Accessibility list to Device Control and Data Access. Its anchor and the
  /// permission behind it did not change. Screen Recording has had its current name since macOS 15,
  /// below ShowAndAsk's minimum of macOS 26.
  public func name(macOSMajor: Int) -> String {
    switch self {
    case .screenRecording: "Screen & System Audio Recording"
    case .accessibility: macOSMajor >= 27 ? "Device Control and Data Access" : "Accessibility"
    }
  }
}
