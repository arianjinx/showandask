import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import ShowAndAskCore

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

  /// The name of its list in System Settings › Privacy & Security on the running macOS. `PrivacyList`
  /// is the one table to change when a macOS update renames or moves a list (27.3 may split Accessibility).
  public var name: String {
    let list: PrivacyList = switch self {
    case .screenRecording: .screenRecording
    case .accessibility: .accessibility
    }
    return list.name(macOSMajor: ProcessInfo.processInfo.operatingSystemVersion.majorVersion)
  }

  /// The deep-link anchor of each list. macOS 27 kept Privacy_Accessibility for the renamed list.
  var anchor: String {
    switch self {
    case .screenRecording: "Privacy_ScreenCapture"
    case .accessibility: "Privacy_Accessibility"
    }
  }

  var settingsURL: URL? {
    URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?\(anchor)")
  }

  static let accessibilityPromptOption = "AXTrustedCheckOptionPrompt"
}
