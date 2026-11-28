import KubbPitch

/// The words of a match that cannot go on here (engine 1.5.0; docs/ONLINE.md "A match you
/// do not have to trust"). The web's are to come (kubb-engine docs/CLIENTS.md "1.5 on top",
/// item 4, gives "This match is out of step. An action from <name> was refused: <why>");
/// when they do, these are made the same. `why` is the engine's own fixed sentence ("a
/// throw for the other side"), never text a member wrote.
public enum TrustWords {
  public static let title = "Out of step"
  public static let outOfStep = "This match is out of step."
  /// The host's way on: back to the lobby for a new match, which every member sees from
  /// its start.
  public static let newMatch = "NEW MATCH"
  /// The host took this member off the pitch (the pitch protocol's revision 2, `kick`):
  /// the web's words.
  public static let kickedTitle = "Taken off this pitch"
  public static let kicked = "The host took you off this pitch."
  /// A lobby change while a match runs is the host's (revision 2's `not-host` on a `set`):
  /// the web's words.
  public static let hostOnlyDuringMatch = "Only the host changes the pitch during a match."

  public static func line(_ o: OutOfStep, name: String?) -> String {
    let who = name.flatMap { $0.isEmpty ? nil : $0 } ?? "another player"
    switch o.kind {
    case .refused:
      return outOfStep + " An action from \(who) was refused" + (o.why.map { ": \($0)." } ?? ".")
    case .differs:
      return outOfStep + " This phone and \(who) no longer agree on it."
    case .unverified:
      return outOfStep + " The pitch offered a state this phone cannot check from the match's start."
    case .partWay:
      return outOfStep
        + " This phone joined it part way, so it cannot check it from its start. You can play from the next match."
    case .start:
      return outOfStep + " Its start is not one the game makes."
    }
  }
}
