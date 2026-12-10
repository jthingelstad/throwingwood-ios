import Foundation

/// Arriving at a pitch (2.1.2, the Arriving board; the web's src/ui/welcome.js, #342): the
/// welcome a device that has never played sees before the lobby, the pitch first, in the
/// web's `WELCOME_WORDS`.
public enum WelcomeWords {
  public static func invitedKicker(_ scene: String?) -> String {
    guard let scene, !scene.isEmpty else { return "YOU'RE INVITED" }
    return "YOU'RE INVITED · \(scene.uppercased())"
  }
  public static func invited(_ host: String) -> String { "\(host) invited you to a game of kubb" }
  public static let invitedNobody = "You’re invited to a game of kubb"
  public static func asked(_ host: String) -> String { "\(host) asked you to throw wood on their pitch." }
  /// The landing page's two sentences on kubb.
  public static let kubb =
    "Throw batons at the other team’s kubbs. Knock them all down, then topple the king."
  public static func side(_ side: String) -> String { "Team \(side)" }
  public static let youWillBe = "You'll play as"
  public static let join = "JOIN THE GAME"
  public static let watch = "JUST WATCH"
  public static let howto = "HOW TO THROW"
  /// The card's title: the pitch's name first; until it has one, who invited them.
  public static func title(pitch: String?, host: String?) -> String {
    if let pitch { return pitch }
    if let host { return invited(host) }
    return invitedNobody
  }
  /// The line under a named pitch's title, once the host is known.
  public static func askedLine(pitch: String?, host: String?) -> String? {
    guard pitch != nil, let host else { return nil }
    return asked(host)
  }
}

/// Join with a code (the Arriving board's third phone; the web's `JOIN_WORDS`).
public enum JoinWords {
  public static let title = "Join with a code"
  public static let lead = "The letters at the end of the host's link, or paste the whole link."
  public static let label = "Pitch code or link"
  public static let join = "JOIN"
  public static let cancel = "CANCEL"
  public static let wrong = "No pitch with that code. Check the letters, or paste the whole link."
  public static func found(_ code: String) -> String { "Pitch \(code.uppercased())" }
  /// The home's door to it, and the not-found card's.
  public static let open = "JOIN WITH A CODE"
  public static let another = "JOIN ANOTHER"
}

/// The pitch code in what was typed or pasted (the web's `readCode`): a code as the host
/// read it out (spaces, dashes and capitals left out) or a pitch's link (`/p/<code>`, with
/// or without the rest of its address and whatever text comes with it), else nil.
public enum JoinCode {
  public static func read(_ text: String) -> String? {
    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return nil }
    var raw = Substring(t)
    if let p = t.range(of: "/p/", options: .caseInsensitive) {
      let rest = t[p.upperBound...]
      raw = rest.prefix { !"/?#".contains($0) && !$0.isWhitespace }
    }
    let code = String(raw.filter { !$0.isWhitespace && $0 != "-" }).lowercased()
    guard (8...24).contains(code.count), code.allSatisfy({ alphabet.contains($0) }) else { return nil }
    return code
  }
  private static let alphabet = Set("abcdefghjkmnpqrstuvwxyz23456789")
}
