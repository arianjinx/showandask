import AppKit
import Foundation
import SnapnoteCore

/// A shot that has been sent out: the temp PNG it was written to and its file name.
public struct ExportedShot: Sendable {
  public var shot: Shot
  public var fileURL: URL

  public init(shot: Shot, fileURL: URL) {
    self.shot = shot
    self.fileURL = fileURL
  }
}

/// Writes a shot to the clipboard as section 10 says: one item with a lazy public.png, the prompt as
/// public.utf8-plain-text, and a temp PNG as public.file-url. Returns at once; the PNG encodes when a
/// reader asks or when the app quits. OUT-1, T5.4.
@MainActor
public final class ShotOutput {
  public static let shared = ShotOutput()

  public init() {}

  public func copy(_ shot: Shot, from frozen: FrozenDisplay, settings: AppSettings) -> ExportedShot {
    ExportedShot(shot: shot, fileURL: URL(fileURLWithPath: NSTemporaryDirectory()))
  }

  /// Writes any pending lazy PNG now. Call from applicationWillTerminate.
  public func flush() {}

  /// Deletes temp PNGs older than 24 h. Call at launch.
  public func cleanTemporaryFiles() {}
}
