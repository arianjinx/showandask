import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

/// The two permissions ShowAndAsk asks for. Screen Recording is required, Accessibility optional.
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

  /// Where each permission lives in System Settings. The one table to change when a macOS update
  /// moves a list (27.3 may split Accessibility).
  struct Pane: Sendable {
    let anchor: String
    let name: String
  }

  var pane: Pane {
    switch self {
    case .screenRecording: Pane(anchor: "Privacy_ScreenCapture", name: "Screen & System Audio Recording")
    case .accessibility: Pane(anchor: "Privacy_Accessibility", name: "Accessibility")
    }
  }

  var settingsURL: URL? {
    URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?\(pane.anchor)")
  }

  static let accessibilityPromptOption = "AXTrustedCheckOptionPrompt"
}
