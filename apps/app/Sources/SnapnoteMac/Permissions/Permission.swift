import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

/// The two permissions Snapnote asks for. Screen Recording is required, Accessibility optional.
public enum Permission: String, CaseIterable, Sendable {
  case screenRecording, accessibility

  public var isGranted: Bool {
    switch self {
    case .screenRecording: CGPreflightScreenCaptureAccess()
    case .accessibility: AXIsProcessTrusted()
    }
  }

  /// Shows the system prompt where macOS has one.
  public func request() {
    switch self {
    case .screenRecording:
      _ = CGRequestScreenCaptureAccess()
    case .accessibility:
      let options = [Self.accessibilityPromptOption: true] as CFDictionary
      _ = AXIsProcessTrustedWithOptions(options)
    }
  }

  /// Opens the matching System Settings pane.
  public func openSettings() {
    if let url = settingsURL { NSWorkspace.shared.open(url) }
  }

  var settingsURL: URL? {
    URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?\(settingsAnchor)")
  }

  var settingsAnchor: String {
    switch self {
    case .screenRecording: "Privacy_ScreenCapture"
    case .accessibility: "Privacy_Accessibility"
    }
  }

  static let accessibilityPromptOption = "AXTrustedCheckOptionPrompt"
}
