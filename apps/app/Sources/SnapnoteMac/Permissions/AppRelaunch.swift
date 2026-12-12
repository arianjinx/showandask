import AppKit

/// Starts a new copy of this app, then quits this one. macOS needs it before a fresh Screen
/// Recording grant reaches capture.
public enum AppRelaunch {
  /// Passed to the new copy so onboarding resumes at the permission steps.
  public static let resumeArgument = "--resume-permissions"

  public static func relaunch() {
    let configuration = NSWorkspace.OpenConfiguration()
    configuration.createsNewApplicationInstance = true
    configuration.arguments = [resumeArgument]
    NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
      guard error == nil else { return }
      DispatchQueue.main.async { NSApp.terminate(nil) }
    }
  }
}
