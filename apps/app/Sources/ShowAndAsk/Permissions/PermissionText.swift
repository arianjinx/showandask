import ShowAndAskMac

/// What each permission unlocks and what still works without it, in the words every surface shows.
/// Each claim matches the code: capture is the only reader of screen pixels, the Accessibility reader
/// only reads frames, and the gate refuses any network call.
extension Permission {
  var name: String {
    switch self {
    case .screenRecording: "Screen Recording"
    case .accessibility: "Accessibility"
    }
  }

  var unlocks: String {
    switch self {
    case .screenRecording: "Capture any window, element or area on your screen."
    case .accessibility: "Snap to the buttons, cards and panels inside a window."
    }
  }

  var without: String {
    switch self {
    case .screenRecording: "Without it, you can still mark up an image you copy."
    case .accessibility: "Without it, whole windows and shapes still snap."
    }
  }

  var symbol: String {
    switch self {
    case .screenRecording: "rectangle.dashed.badge.record"
    case .accessibility: "cursorarrow.rays"
    }
  }

  /// The promise beside the ask, so the macOS wording does not read wider than what ShowAndAsk does.
  var safety: String {
    switch self {
    case .screenRecording: "ShowAndAsk sends nothing over the network. A shot leaves this Mac only when you paste it."
    case .accessibility: "ShowAndAsk only reads where things sit on screen. It never clicks or types for you."
    }
  }
}
