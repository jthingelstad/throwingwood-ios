import Foundation

/// Your pitches and a pitch's card (Throwing Wood 3.0; the web's src/ui/playing-now.js,
/// src/ui/pitch-card.js and src/net/finding.js `FIND_WORDS`, word for word): one list of
/// the pitches a signed-in player made, plays on and follows (`account/pitches`), each name
/// opening the pitch's card (`GET pitch/<code>`), where its owner alone sees the PIN and
/// PULL UP STAKES.
public enum YourPitchesWords {
  public static let title = "Your pitches"
  public static let lead =
    "Pitches you made, play on and follow, the latest game first. Tap a name to see who plays there."
  public static let none = "No pitches yet. START A PITCH, or play on one signed in, and it shows here."
  public static let made = "YOURS"
  public static let open = "OPEN"
  public static let unfollow = "UNFOLLOW"
  public static let offline = "Couldn't load your pitches."
  public static let aPitch = "A pitch"
  /// "Last game yesterday · you played 3", or "No games yet".
  public static func line(_ p: PitchRecord, now: Date = Date(), calendar: Calendar = .current) -> String {
    [
      p.last.map { "Last game \(dayWords(ms: $0, now: now, calendar: calendar))" } ?? "No games yet",
      p.plays == 1 ? "you played 1" : p.plays > 0 ? "you played \(p.plays)" : nil,
    ].compactMap { $0 }.joined(separator: " · ")
  }
  /// The web's `dayWords`: today, yesterday, a weekday within the week, else "3 Dec".
  public static func dayWords(ms: Int, now: Date = Date(), calendar: Calendar = .current) -> String {
    let at = Date(timeIntervalSince1970: Double(ms) / 1000)
    let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: at), to: calendar.startOfDay(for: now)).day ?? 0
    if days <= 0 { return "today" }
    if days == 1 { return "yesterday" }
    let f = DateFormatter()
    f.calendar = calendar
    f.timeZone = calendar.timeZone
    if days < 7 {
      f.locale = Locale(identifier: "en_US")
      f.dateFormat = "EEEE"
    } else {
      f.locale = Locale(identifier: "en_GB")
      f.dateFormat = "d MMM"
    }
    return f.string(from: at)
  }
  /// The web's `topPlayed`: the pitches played on most (`plays`), then the latest game,
  /// three at most; none never played on.
  public static func topPlayed(_ list: [PitchRecord], _ n: Int = 3) -> [PitchRecord] {
    Array(
      list.filter { $0.plays > 0 }
        .sorted { ($0.plays, $0.last ?? 0) > ($1.plays, $1.last ?? 0) }
        .prefix(n))
  }
  /// The profile's row (Settings' Account rows) and another player's (their card).
  public static let mostYours = "PITCHES YOU PLAY ON MOST"
  public static let mostTheirs = "PLAYS MOST ON"
  public static func games(_ n: Int) -> String { n == 1 ? "1 game" : "\(n) games" }
}

/// A pitch's card (the web's `PITCH_CARD_TEXT`).
public enum PitchCardWords {
  public static let kicker = "PITCH"
  public static let done = "DONE"
  public static let open = "OPEN"
  public static let loading = "Loading the pitch..."
  public static let none = "This pitch was made before pitches kept a record, so there is nothing to show."
  public static let failed = "Couldn't load this pitch."
  public static let tryAgain = "TRY AGAIN"
  public static func games(_ n: Int) -> String {
    n == 0 ? "No games played here yet" : n == 1 ? "1 game played here" : "\(n) games played here"
  }
  public static let quick = "Quick Pitch"
  public static let regulars = "REGULARS"
  public static let regularsNone = "No regulars yet. Signed-in players who play here show up here."
  public static func regularGames(_ n: Int) -> String { n == 1 ? "1 game" : "\(n) games" }
  public static let pin = "PIN"
  public static let pinNote = "Only you see it. Tell the players you invite."
  public static let yours = "You made this pitch."
  public static let stakes = "PULL UP STAKES"
  public static func stakesTitle(_ name: String) -> String { "Pull up stakes on \(name)?" }
  public static let stakesLead =
    "It fades at once: it leaves every list, and no new game starts on it. Its games are kept, and so is everything players earned there."
  public static let keep = "KEEP IT"
  public static let stakesFailed = "Couldn't pull up stakes. Try again."
  public static let stakesNotOwner = "Only the player who made this pitch can pull up stakes."
  public static func stakesDone(_ name: String) -> String { "\(name) has faded. Its games are kept." }
  /// "Beach · Open, nearby" (the web's `pitchLine`): the scene's name and the mode, either
  /// left out when unknown.
  public static func line(_ p: PitchRecord, sceneName: String?) -> String {
    [sceneName, p.quick ? quick : p.mode?.words].compactMap { $0 }.joined(separator: " · ")
  }
}
