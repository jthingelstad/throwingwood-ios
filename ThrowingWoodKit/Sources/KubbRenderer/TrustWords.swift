import KubbPitch

/// The words of a match that cannot go on here (engine 1.5.0; docs/ONLINE.md "A match you
/// do not have to trust") and of the pitch protocol's revision 2: the web's own
/// (src/ui/out-of-step.js and its pitch words), kept here in one place.
public enum TrustWords {
  // the web's src/ui/out-of-step.js, in the app's casing (titles in sentence case, buttons
  // and the status line in capitals)
  public static let title = "Out of step"
  public static let outOfStep = "This match is out of step."
  /// A player's card, and the host's.
  public static let player = "This match is out of step. Wait for the host, or leave the pitch."
  public static let host = "This match is out of step. You can take a player off this pitch, start a new match, or leave."
  public static let wait = "WAIT"
  public static let leave = "LEAVE THE PITCH"
  public static let newMatch = "NEW MATCH"
  public static func takeOff(_ name: String) -> String { "TAKE OFF \(name.uppercased())" }
  /// The status line over the match while a player waits.
  public static let status = "THIS MATCH IS OUT OF STEP."
  /// The host's lobby control on a member's row, and its question.
  public static let takeOffButton = "TAKE OFF"
  public static func takeOffLabel(_ name: String) -> String { "Take \(name) off this pitch" }
  public static let takeOffQuestion = "Take off this pitch?"
  public static func takeOffDetail(_ name: String) -> String {
    "\(name) leaves this pitch and cannot join it again. Anyone else can still join with the link."
  }
  public static let cancel = "CANCEL"
  /// The host took this member off the pitch (the pitch protocol's revision 2, `kick`).
  public static let kickedTitle = "Taken off this pitch"
  public static let kicked = "The host took you off this pitch."
  /// The States board's refused joins (the 2.1.2 design; the web's words, UPDATE for its
  /// RELOAD).
  public static let noPitchTitle = "No such pitch"
  public static let noPitch = "No pitch with that code. It may have closed: a pitch closes 30 days after its last game."
  public static let fullTitle = "This pitch is full"
  public static let full = "This pitch is full. Watch it: a watcher can take a seat when one opens."
  public static let updateTitle = "Update needed"
  public static let update = "This pitch plays on a newer Throwing Wood."
  /// A lobby change while a match runs is the host's (revision 2's `not-host` on a `set`).
  public static let hostOnlyDuringMatch = "Only the host changes the pitch during a match."

  /// The card's line: the host's or a player's. What was refused (`OutOfStep`: its kind,
  /// the engine's `why`, the action's `seq`) is kept for the diagnostics, not shown, as on
  /// the web.
  public static func line(host isHost: Bool) -> String { isHost ? host : player }
}
