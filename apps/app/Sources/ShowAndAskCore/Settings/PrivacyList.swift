import Foundation

/// A list under System Settings › Privacy & Security, named the way the running macOS names it, so
/// every ask points at a name the person can find. ONB-3.
public enum PrivacyList: Sendable, CaseIterable {
  case screenRecording, accessibility

  /// The Accessibility list was renamed twice: Device Control and Data Access on macOS 27.0 to 27.2, then
  /// System & App Protection Override from 27.3, when a new Accessibility list took only assistive apps.
  /// Its anchor and the permission behind it did not change. Screen Recording has had its current name
  /// since macOS 15, below ShowAndAsk's minimum of macOS 26.
  public func name(macOS version: OperatingSystemVersion) -> String {
    switch self {
    case .screenRecording: "Screen & System Audio Recording"
    case .accessibility:
      switch (version.majorVersion, version.minorVersion) {
      case let (major, minor) where major > 27 || (major == 27 && minor >= 3): "System & App Protection Override"
      case (27, _): "Device Control and Data Access"
      default: "Accessibility"
      }
    }
  }
}
