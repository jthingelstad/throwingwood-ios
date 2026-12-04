import Foundation

/// Whether the Vision Pro's life-size throw by hand can see the hands (ARKit's hand
/// tracking), and what the coach line and the board say when it cannot (QA visionos 9,
/// RELEASE-1.8.0 M4). The hand's pull and pinch need hand tracking; without it the wood is
/// still taken with the system's pinch, pulled back and let go, with a pinch on the solid
/// mark, and Throw by holding needs no hands at all, so the game always plays on. Pure words and rules: the headset's `HandTracker` sets the state.
public enum HandAccess: Equatable, Sendable {
  /// Not known yet: the permission is being asked, or the space is opening.
  case asking
  /// Hands are tracked: the throw by hand works.
  case tracking
  /// The person said Don't Allow, or turned it off in Settings.
  case denied
  /// This device has no hand tracking (the simulator).
  case unsupported
  /// It was allowed but could not start.
  case failed
  /// It was running and stopped (the session was interrupted).
  case lost
  /// It runs, but no hand has been seen for a long while with the throw waiting.
  case unseen

  /// No hand has been seen for this long, with the person's throw waiting: `unseen`.
  public static let unseenAfter: Double = 10

  /// The throw by hand cannot be used now, so the words below are shown.
  public var swingOff: Bool {
    switch self {
    case .asking, .tracking: false
    case .denied, .unsupported, .failed, .lost, .unseen: true
    }
  }

  /// Where hand tracking is allowed (visionOS Settings, the app's own page).
  public static let settingsPath = "Settings, Apps, Throwing Wood"
  /// The board's one button: Throw by holding on.
  public static let holdButton = "Turn on Throw by holding"

  /// The coach line by the wood while the swing is off: short, every throw.
  public var coachLine: String? {
    switch self {
    case .asking, .tracking: nil
    case .denied:
      "Throwing by hand needs hand tracking. Allow it in \(Self.settingsPath), or turn on Throw by holding."
    case .unsupported, .failed:
      "Throwing by hand needs hand tracking, which is not available. Turn on Throw by holding."
    case .lost:
      "Hand tracking stopped, so throwing by hand is off. Turn on Throw by holding."
    case .unseen:
      "Throwing by hand needs your hand in view. Or turn on Throw by holding."
    }
  }

  /// The board's lines while the throw by hand is off: what is wrong, how to allow it where that
  /// helps, and the two ways to throw without it.
  public var boardLines: [String]? {
    let holding = "Throw by holding works without hand tracking."
    // with no hand tracking running, the system's own pinch and drag throws too: the wood
    // pulled back and let go, then a pinch on the solid mark
    let without = holding + " You can also pinch the wood, pull it back, let go and pinch on the solid mark."
    switch self {
    case .asking, .tracking: return nil
    case .denied:
      return [
        "Throwing by hand needs hand tracking, and it is off for Throwing Wood.",
        "To allow it, open \(Self.settingsPath).", without,
      ]
    case .unsupported:
      return ["Throwing by hand needs hand tracking, and this device does not have it.", without]
    case .failed:
      return ["Throwing by hand needs hand tracking, and it could not start.", without]
    case .lost:
      return ["Hand tracking stopped, so throwing by hand is off for now.", without]
    case .unseen:
      return ["Throwing by hand needs hand tracking to see your hand. Keep it in front of you.", holding]
    }
  }
}
