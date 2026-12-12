import Foundation

/// The two permissions Snapnote asks for. Screen Recording is required, Accessibility optional.
public enum Permission: String, CaseIterable, Sendable {
  case screenRecording, accessibility

  public var isGranted: Bool { false }

  /// Shows the system prompt where macOS has one.
  public func request() {}

  /// Opens the matching System Settings pane.
  public func openSettings() {}
}
