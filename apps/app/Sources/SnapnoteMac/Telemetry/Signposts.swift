import Foundation
import os

/// os_signpost intervals for every speed budget in section 6.
public enum Budget: String, CaseIterable, Sendable {
  case hotkeyToOverlay, returnToClipboard, overlayDismiss, axPrefetch, visionDetect
}

public enum Signposts {
  public static let log = OSLog(subsystem: "me.arianpradana.snapnote", category: .pointsOfInterest)

  public static func begin(_ budget: Budget) -> OSSignpostID {
    let id = OSSignpostID(log: log)
    return id
  }

  public static func end(_ budget: Budget, _ id: OSSignpostID) {}
}
