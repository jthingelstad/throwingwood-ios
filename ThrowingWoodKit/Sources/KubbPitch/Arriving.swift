import Foundation

/// Arriving at a pitch (2.1.2, the Arriving board; the web's src/ui/welcome.js, #342): the
/// welcome a device that has never played sees before the lobby, the pitch first, in the
/// web's `WELCOME_WORDS`.
public enum WelcomeWords {
  public static let back = "BACK"
  public static let title = "Jump in as a guest?"
  public static let titleSignedIn = "Jump in?"
  public static let picked = "A name we picked for you."
  public static let yours = "Your profile's name."
  public static let join = "PLAY AS GUEST"
  public static let joinSignedIn = "PLAY"
  public static let signIn = "SIGN IN"
  public static func why(_ pitch: String?) -> String {
    pitch.map { "Sign in to keep this game, earn badges and follow \($0)." }
      ?? "Sign in to keep this game and earn badges."
  }
  public static let pin = "PIN"
  public static func playing(_ names: [String]) -> String {
    names.count > 2 ? "\(names[0]) and \(names.count - 1) more playing" : "\(names.joined(separator: " and ")) playing"
  }
  public static func hosting(_ host: String) -> String { "\(host)'s pitch" }
  public static let watch = "JUST WATCH"
  public static let howto = "HOW TO THROW"
  /// "Beach · PIN · Sam playing" (the web's `arrivingLine`): the scene, PIN when it has
  /// one, then who is on a side, else whose pitch it is.
  public static func line(scene: String?, pin: Bool, people: [String], host: String?) -> String {
    let names = people.filter { !$0.isEmpty }
    return [
      scene, pin ? Self.pin : nil,
      names.isEmpty ? host.map(hosting) : playing(names),
    ].compactMap { $0 }.joined(separator: " · ")
  }
}

/// Join with a code (the Arriving board's third phone; the web's `JOIN_WORDS`).
public enum JoinWords {
  public static let title = "Join with a code"
  public static let lead = "The code at the end of the host's link, or paste the whole link."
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
