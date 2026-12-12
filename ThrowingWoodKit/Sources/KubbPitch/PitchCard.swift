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

/// A pitch's card (the 3.0 polish; the web's src/ui/pitch-card.js `PITCH_CARD_TEXT`, word
/// for word): the head, the facts, Made by, Played here and who played here, Following,
/// the owner's band and asking first, a faded pitch.
public enum PitchCardWords {
  public static let kicker = "Pitch"
  public static let done = "DONE"
  public static let open = "OPEN"
  public static let openAgain = "OPEN AGAIN"
  public static let share = "SHARE"
  public static let loading = "Loading the pitch..."
  public static let none = "This pitch was made before pitches kept a record, so there is nothing to show."
  public static let failed = "Couldn't load this pitch."
  public static let tryAgain = "TRY AGAIN"
  public static let quick = "Quick Pitch"
  public static let pin = "PIN"
  public static func mode(_ m: PitchVisibility) -> String {
    switch m {
    case .invite: "Invite"
    case .open: "Open"
    case .nearby: "Nearby"
    }
  }
  public static func games(_ n: Int) -> String { n == 1 ? "1 game" : "\(n) games" }
  public static func lastOne(_ when: String) -> String { "last one \(when)" }
  public static func youPlayed(_ n: Int) -> String { "you played \(n)" }
  public static func on(_ n: Int) -> String { n == 0 ? "nobody on now" : "\(n) on now" }
  public static let madeBy = "Made by"
  public static func madeIt(_ when: String) -> String { when.isEmpty ? "made it" : "made it \(when)" }
  public static let playedHere = "Played here"
  public static func players(_ n: Int) -> String { n == 1 ? "1 player" : "\(n) players" }
  public static let playedNone = "Nobody signed in has played here yet."
  public static let you = "You"
  public static func seeAll(_ n: Int) -> String { "SEE ALL \(n)" }
  public static func playedTitle(_ name: String) -> String { "\(name) · played here" }
  public static func playedFacts(players n: Int, games: Int) -> String { "\(players(n)) · \(Self.games(games))" }
  public static let sortGames = "Most games"
  public static let sortLast = "Last played"
  public static let madeItRow = "Made it"
  public static func showMore(_ n: Int) -> String { "SHOW \(n) MORE" }
  public static let back = "BACK"
  public static let following = "Following"
  public static let followingNote = "Find it under Following."
  public static let notFollowing = "Follow this pitch"
  public static let notFollowingNote = "Find it under Following on Pick a pitch."
  public static let follow = "FOLLOW"
  public static let unfollow = "UNFOLLOW"
  public static let followTooMany = "You follow 50 pitches, the most there can be. Unfollow one first."
  public static let followFailed = "Couldn't do that. Try again."
  public static let yours = "You made this pitch"
  public static func scene(_ name: String) -> String { "Scene: \(name)" }
  public static let sceneNote = "A new scene starts with the next game."
  public static let changeScene = "CHANGE SCENE"
  public static func pinDigits(_ d: String) -> String { "PIN \(d)" }
  public static let pinNote = "Only you see it."
  public static let fixed =
    "Who can find it and the PIN were set when you made it. A pitch fades after 90 days without a game."
  public static let stakes = "PULL UP STAKES"
  public static func stakesTitle(_ name: String) -> String { "Pull up stakes at \(name)?" }
  public static let stakesStops = "The pitch, its link and its tag stop working. Nobody can join or watch."
  public static func stakesStays(_ n: Int) -> String {
    n == 1
      ? "The 1 game played here stays in each player's game log."
      : n > 0 ? "The \(n) games played here stay in each player's game log." : "Nothing is lost from anyone's game log."
  }
  public static let cancel = "CANCEL"
  public static let stakesFailed = "Couldn't pull up stakes. Try again."
  public static let stakesNotOwner = "Only the player who made this pitch can pull up stakes."
  public static let stakesDone = "You pulled up stakes. Its games stay in each player's game log."
  public static let fadedTitle = "This pitch has faded."
  public static let fadedText = "Nobody played here for 90 days."
  public static let againFailed = "Couldn't open it again. Try again."
  /// The web's scene words (src/ui/scene-tiles.js `SCENE_TEXT`) for CHANGE SCENE.
  public static func sceneChanged(_ name: String) -> String { "The scene is now \(name). The next game uses it." }
  public static let sceneFailed = "Couldn't change the scene. Try again."
  public static let sceneNotOwner = "Only the player who made this pitch can change its scene."
  /// How many players the card names before SEE ALL.
  public static let cardPlayers = 4

  /// "Beach · Nearby" (the web's `pitchLine`): the scene's name and the mode (Quick Pitch
  /// for one), either left out when unknown; the lock and PIN follow it on the card.
  public static func line(_ p: PitchRecord, sceneName: String?) -> String {
    [sceneName, p.quick ? quick : p.mode.map(mode)].compactMap { $0 }.joined(separator: " · ")
  }
  /// "27 games · last one today · 2 on now" (the web's `pitchFacts`): the games, then
  /// "you played 4" in place of the last game when you played there and did not make it,
  /// then who is on (not on a faded pitch).
  public static func facts(_ p: PitchRecord, now: Date = Date(), calendar: Calendar = .current) -> (
    games: String, rest: [String]
  ) {
    let yours = p.yourGames ?? 0
    let second: String? =
      !p.mine && yours > 0
      ? youPlayed(yours) : p.last.map { lastOne(YouWords.ago(ms: $0, now: now, calendar: calendar)) }
    let on = p.faded == nil ? p.on.map(Self.on) : nil
    return (games(p.games), [second, on].compactMap { $0 })
  }
  /// A row of who played here, all of them: "Made it · 19 games · today".
  public static func playerLine(_ r: PitchPlayersPage.Row, now: Date = Date(), calendar: Calendar = .current) -> String {
    [
      r.maker ? madeItRow : nil, games(r.games),
      r.last.flatMap { r.maker && r.games == 0 ? nil : YouWords.ago(ms: $0, now: now, calendar: calendar) },
    ].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
  }
}

/// You and other players (the 3.0 polish; the web's src/ui/you.js `YOU_TEXT`, word for
/// word): a profile's top, badges, pitches, and another player's page.
public enum YouWords {
  public static let whatPlayersSee = "What players see"
  public static let player = "Player"
  public static let edit = "EDIT"
  public static let share = "SHARE"
  public static let done = "DONE"
  public static let back = "BACK"
  public static let badges = "Badges"
  public static func badgesOwn(_ n: Int, of: Int) -> String { "\(n) of \(of) · newest first" }
  public static func badgesTheirs(_ n: Int) -> String { "\(n) · newest first" }
  public static let all = "ALL"
  public static let noBadgesOwn = "No badges yet. Win a game to earn your first one."
  public static let noBadgesTheirs = "No badges yet. Every game counts toward one."
  public static let pitches = "Pitches"
  public static let playsOn = "Plays on"
  public static func pitchCount(_ n: Int) -> String { n == 1 ? "1 pitch" : "\(n) pitches" }
  public static func seeAll(_ n: Int) -> String { "SEE ALL \(n)" }
  public static let noPitchesOwn = "No pitches yet. Pitches you make and play on show here."
  public static let noPitchesTheirs = "No pitches yet."
  public static func withYou(_ n: Int) -> String { n == 1 ? "1 game with you" : "\(n) games with you" }
  public static func games(_ n: Int) -> String { n == 1 ? "1 game" : "\(n) games" }
  public static let madeIt = "made it"
  public static let youPlayHere = "you play here too"
  public static let following = "following"
  public static func lastGame(_ when: String) -> String { "last game \(when)" }
  public static let noGames = "no games yet"
  public static let loading = "Loading..."
  public static let failed = "Couldn't load this player. Check the connection and try again."
  public static let gone = "Nobody has that tag."
  public static let tryAgain = "TRY AGAIN"
  public static let aPlayer = "A player"
  /// The newest badges a profile's shelf shows, and the pitches before SEE ALL.
  public static let shelfShows = 8
  public static let profilePitches = 3
  /// Rows a group of Your pitches shows before SHOW n MORE, and how close (days) a made
  /// pitch's fading is said.
  public static let groupShows = 10
  public static let fadesSoonDays = 14

  // Your pitches, the full list
  public static let yourTitle = "Your pitches"
  public static func yourLead(_ n: Int) -> String {
    n == 1 ? "1 pitch. The ones you made come first." : "\(n) pitches. The ones you made come first."
  }
  public static let madeByYou = "Made by you"
  public static let playedOn = "Played on"
  public static let followingGroup = "Following"
  public static func showMore(_ n: Int) -> String { "SHOW \(n) MORE" }
  public static func youPlayedCap(_ n: Int) -> String { "You played \(n)" }
  public static func lastGameCap(_ when: String) -> String { "Last game \(when)" }
  public static let noGamesCap = "No games yet"
  public static func fadesIn(_ d: Int) -> String { d <= 1 ? "Fades in 1 day" : "Fades in \(d) days" }
  public static let withoutGame = "without a game"
  public static let faded = "Faded"
  public static let pin = "PIN"
  public static let shared = "LINK COPIED"
  public static let profile = "Profile"
  public static let account = "Account"

  /// The three groups of `account/pitches` (the web's `groupPitches`): a pitch is in one
  /// only, made beats played and played beats following.
  public static func group(_ list: [PitchRecord]) -> (made: [PitchRecord], played: [PitchRecord], following: [PitchRecord]) {
    var made: [PitchRecord] = [], played: [PitchRecord] = [], following: [PitchRecord] = []
    for p in list {
      if p.mine {
        made.append(p)
      } else if p.played || p.plays > 0 {
        played.append(p)
      } else if p.followed {
        following.append(p)
      }
    }
    return (made, played, following)
  }

  public enum Group: String, Sendable { case made, played, following }

  /// A pitch's line in Your pitches (the web's `yourLine`). `fades` is set when a made
  /// pitch fades soon: "Fades in 9 days", drawn in ink before " without a game".
  public static func yourLine(
    _ p: PitchRecord, group: Group, sceneName: String?, now: Date = Date(), calendar: Calendar = .current
  ) -> (text: String, fades: String?) {
    let nowMs = Int(now.timeIntervalSince1970 * 1000)
    let last = p.last.map { ago(ms: $0, now: now, calendar: calendar) }.flatMap { $0.isEmpty ? nil : $0 }
    let join = { (parts: [String?]) in parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ") }
    switch group {
    case .made:
      if p.faded != nil { return (join([sceneName, faded]), nil) }
      if let at = p.fadesAt {
        let days = Int((Double(at - nowMs) / 86_400_000).rounded(.up))
        if days <= fadesSoonDays {
          let f = fadesIn(max(1, days))
          return (join([sceneName, "\(f) \(withoutGame)"]), f)
        }
      }
      let mode: String? =
        switch p.mode {
        case .invite: "Invite"
        case .open: "Open"
        case .nearby: "Open, nearby"
        case nil: nil
        }
      return (join([sceneName, last.map(lastGameCap) ?? noGamesCap, mode, p.pin ? pin : nil]), nil)
    case .played:
      return (join([sceneName, youPlayedCap(p.plays), last]), nil)
    case .following:
      return (join([sceneName, last.map(lastGameCap) ?? noGamesCap]), nil)
    }
  }

  /// The pitches you play on most, for your profile (the web's `playedMost`): your games
  /// there first, then the newest game.
  public static func playedMost(_ list: [PitchRecord], _ n: Int = profilePitches) -> [PitchRecord] {
    Array(list.sorted { a, b in a.plays != b.plays ? a.plays > b.plays : (a.last ?? 0) > (b.last ?? 0) }.prefix(n))
  }
  /// Your games on a pitch, at its row's right on your profile.
  public static func profileNote(_ p: PitchRecord) -> String? { p.plays > 0 ? games(p.plays) : nil }
  /// A pitch's line on your profile: "Beach · made it · last game today".
  public static func profileLine(_ p: PitchRecord, sceneName: String?, now: Date = Date(), calendar: Calendar = .current)
    -> String
  {
    let when = p.last.map { ago(ms: $0, now: now, calendar: calendar) }
    let last = when == nil ? noGames : p.mine ? lastGame(when!) : when!
    let role = p.mine ? madeIt : !(p.plays > 0) && p.followed ? following : nil
    return [sceneName, role, last].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
  }

  /// When something was, in a few words (the web's `agoWords`): "today", "yesterday", a
  /// weekday within the week, "last week", else "in October" (and the year when it was
  /// not this one).
  public static func ago(ms: Int, now: Date = Date(), calendar: Calendar = .current) -> String {
    guard ms > 0 else { return "" }
    let at = Date(timeIntervalSince1970: Double(ms) / 1000)
    let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: at), to: calendar.startOfDay(for: now)).day ?? 0
    if days <= 0 { return "today" }
    if days == 1 { return "yesterday" }
    let f = DateFormatter()
    f.calendar = calendar
    f.timeZone = calendar.timeZone
    f.locale = Locale(identifier: "en_US")
    if days < 7 {
      f.dateFormat = "EEEE"
      return f.string(from: at)
    }
    if days < 14 { return "last week" }
    f.dateFormat = "MMMM"
    let month = f.string(from: at)
    let year = calendar.component(.year, from: at)
    return year == calendar.component(.year, from: now) ? "in \(month)" : "in \(month) \(year)"
  }
  /// "Camping king · Duluth, MN" (the web's `kingLine`): the avatar's name, then the city
  /// when one is set.
  public static func kingLine(avatar: String?, city: String?) -> String {
    [avatar, city].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
  }
  /// A pitch's line on a player's page: "Beach · made it · 14 games · you play here too".
  public static func playerPitchLine(_ p: PlayerPitch, sceneName: String?, youPlay: Bool) -> String {
    [sceneName, p.made ? madeIt : nil, p.games.map(games), youPlay ? youPlayHere : nil]
      .compactMap { $0 }.joined(separator: " · ")
  }
}

/// One of the Open pitches a player plays on (`tag/<TAG>`'s `pitchList`, the 3.0 polish).
public struct PlayerPitch: Equatable, Sendable, Identifiable {
  public let code: String?
  public let name: String?
  public let tag: String?
  public let scene: String?
  /// The player's games there.
  public let games: Int?
  /// They made it.
  public let made: Bool
  public var id: String { code ?? tag ?? name ?? "" }
  public init(code: String?, name: String?, tag: String?, scene: String?, games: Int?, made: Bool) {
    (self.code, self.name, self.tag, self.scene, self.games, self.made) = (code, name, tag, scene, games, made)
  }
  static func read(_ n: JSONNode) -> PlayerPitch? {
    guard n.kind == .object else { return nil }
    let code = n["code"]?.string.flatMap { OpenGames.isCode($0) ? $0 : nil }
    let name = n["name"]?.string.flatMap { $0.isEmpty || $0.count > 80 ? nil : $0 }
    let tag = Tags.read(n["tag"]?.string)
    guard code != nil || name != nil || tag != nil else { return nil }
    return PlayerPitch(
      code: code, name: name, tag: tag, scene: n["scene"]?.string, games: n["games"]?.int.map { max(0, $0) },
      made: n["made"]?.bool == true)
  }
}
