import Foundation

// Another player (Throwing Wood 2.1.2, the design's Player board; the web's
// src/ui/player-sheet.js): tap a name, see who it is. The words and the parts worked out
// from a card; the sheet is the app's PlayerSheet.swift.

public enum PlayerWords {
  public static let close = "CLOSE"
  public static let view = "VIEW PROFILE"
  public static let done = "DONE"
  public static let kicker = "PLAYER"
  public static let badges = "BADGES"
  /// MUTE HOLLERS (the Hollers board): a person's sheet, this device's alone.
  public static let mute = "MUTE HOLLERS"
  public static let unmute = "UNMUTE HOLLERS"
  public static let muted = "Muted: their hollers stop on your screen only. They are not told."
  public static func team(_ side: String) -> String { "Team \(side)" }
  /// "31 levels of badges", or "No badges yet" (the web's #409).
  public static func levels(_ n: Int) -> String { n > 0 ? "\(n) \(n == 1 ? "level" : "levels") of badges" : "No badges yet" }
  public static func levelsOf(_ n: Int, _ of: Int) -> String { "\(n) of \(of) levels" }
  public static let guest = "Guest · no profile yet"
  public static let plays: [String: String] = [
    "beginner": "Plays like a beginner",
    "club": "Plays like a club player",
    "pro": "Plays like a pro",
  ]
  /// "Open Salty Moss's profile": what a name's button says to VoiceOver.
  public static func openLabel(_ name: String) -> String { "\(name), player" }

  /// "Beach king · Göteborg, Sweden": the avatar's name, then the card's place.
  public static func cardLine(avatar: String?, card: MemberCard) -> String {
    [avatar ?? "", card.place].filter { !$0.isEmpty }.joined(separator: " · ")
  }

  /// "Team B · 31 levels of badges".
  public static func teamLine(side: String?, levels: Int?) -> String {
    [side.map(team), levels.map(Self.levels)].compactMap { $0 }.joined(separator: " · ")
  }

  /// The five highest: level first, then the list's order (the web's `topBadges`).
  public static func top(_ board: BadgeBoard?, _ n: Int = 5) -> [BoardBadge] {
    guard let board else { return [] }
    return board.badges.enumerated().filter { $0.element.level > 0 }
      .sorted { $0.element.level != $1.element.level ? $0.element.level > $1.element.level : $0.offset < $1.offset }
      .prefix(n).map(\.element)
  }
}

/// The lobby's own words, the web's src/ui/lobby.js `LOBBY_TEXT` and
/// src/ui/lobby-sheets.js `LOBBY_SHEET_TEXT` (the 3.0 polish's Lobby and LobbySheets
/// boards).
public enum LobbyWords {
  /// Where nobody is off the teams (the web's #409).
  public static let noneWatching = "No one watching"
  public static let you = "You"
  public static let guest = "guest"
  public static let host = "host"
  public static let share = "SHARE"
  public static func join(_ side: String) -> String { "JOIN \(side)" }
  public static func full(_ side: String) -> String { "TEAM \(side) IS FULL" }
  public static let addBot = "ADD BOT"
  public static func addBotLabel(_ side: String) -> String { "Add a bot to Team \(side)" }
  public static let level = "Level"
  public static func levelLabel(_ name: String) -> String { "\(name)'s level" }
  public static let watching = "Watching"
  public static let watchNone = "Nobody"
  public static let game = "This game"
  public static let options = "OPTIONS"
  public static let back = "BACK"
  public static let play = "PLAY"
  public static let changeScene = "CHANGE SCENE"
  /// What the head's picture says to VoiceOver: it opens the pitch's card.
  public static let pitchCardLabel = "The pitch's card"
  public static let quick = "Quick Pitch"
  public static let quickLine = "today only"
  public static let quickNote = "Sign in to make a pitch that lasts."
  public static let house = "House"
  public static let pin = "PIN"
  public static let nobody = "Nobody yet."
  public static let computerSide = "The computer plays this side."
  public static func waiting(_ host: String?) -> String {
    host.map { "Waiting for \($0) to start." } ?? "Waiting for the host to start."
  }
  public static func modeWord(_ mode: PitchVisibility) -> String {
    switch mode {
    case .invite: "Invite"
    case .open: "Open"
    case .nearby: "Nearby"
    }
  }
  /// "Std" in the lobby's narrow places (the Lobby board).
  public static let throwShort = ["easy": "Easy", "standard": "Std", "hard": "Hard"]
  public static func throwShort(_ level: String?) -> String { throwShort[level ?? "standard"] ?? "Std" }

  /// The head's line of facts: "Beach · Nearby" with the PIN after it (the lock is
  /// drawn), a house pitch's "Park · House · Club", a Quick Pitch's "Park · today only".
  public static func headFacts(
    scene: String, mode: PitchVisibility?, pin: Bool, quick: Bool, house: String?
  ) -> (words: String, pin: Bool) {
    if quick { return ([scene, quickLine].joined(separator: " · "), false) }
    if let house { return ([scene, Self.house, levelWord(house)].joined(separator: " · "), false) }
    return ([scene, mode.map(modeWord)].compactMap { $0 }.joined(separator: " · "), pin)
  }
  /// "Lea Moss, Tom Reyes and 4 more"; "Nobody".
  public static func watchingLine(_ names: [String]) -> String {
    if names.isEmpty { return watchNone }
    if names.count <= 2 { return names.joined(separator: ", ") }
    return "\(names.prefix(2).joined(separator: ", ")) and \(names.count - 2) more"
  }

  /// The game's rows as the lobby names them (the Pickers board), in its order, the empty
  /// side's last.
  public static let order = ["opening", "raising", "wind", "togo", "computer"]
  public static let rows = [
    "opening": "First turns", "raising": "Raise kubbs", "wind": "Wind", "togo": "Throw for first",
  ]
  public static let values = [
    "opening": ["2-4-6": "2, 4, 6", "six": "6 batons"],
    "raising": ["hand": "By hand", "auto": "Auto"],
  ]
  public static let notes = [
    "opening": [
      "2-4-6": "The first team throws 2 batons, the next 4, then 6 each.",
      "six": "Every turn is 6 batons, the first one too.",
    ],
    "togo": ["on": "A throw at the king picks who goes first.", "off": "Team A throws first."],
  ]
  /// "2-4-6 · raise by hand · wind off · throw for first · empty side: Club Bot" (the
  /// "This game" line). `wind` is the wind row's own word for its value; `computer` the
  /// empty side's level, given while a side is empty.
  public static func gameLine(_ options: [String: String], wind: String?, computer: String?) -> String {
    let opening = ["2-4-6": "2-4-6", "six": "6 batons"][options["opening"] ?? ""]
    let raising = ["hand": "raise by hand", "auto": "raise auto"][options["raising"] ?? ""]
    let windWord = options["wind"] != nil ? "wind \((wind ?? options["wind"] ?? "").lowercased())" : nil
    let togo = options["togo"] == "on" ? "throw for first" : nil
    let empty = computer.flatMap { $0 == "kid" ? nil : "empty side: \(botName($0))" }
    return [opening, raising, windWord, togo, empty].compactMap { $0 }.joined(separator: " · ")
  }
  public static func setBy(_ host: String) -> String { "\(host) (host) sets these." }

  // MARK: the sheets (LOBBY_SHEET_TEXT)

  public static let player = "Player"
  public static let bot = "Bot"
  public static let close = "CLOSE"
  public static let done = "DONE"
  public static let cancel = "CANCEL"
  public static let noProfile = "No profile yet."
  public static let topBadges = "Top badges"
  public static let hostBand = "You are the host"
  public static func move(_ side: String) -> String { "MOVE TO TEAM \(side)" }
  public static let remove = "REMOVE FROM PITCH"
  public static let removeBot = "REMOVE BOT"
  public static let addABot = "Add a bot"
  public static func watchingTitle(_ n: Int) -> String { "Watching · \(n)" }
  /// The kick's question (the Confirms board).
  public static func removeQuestion(_ name: String) -> String { "Remove \(name)?" }
  public static func removeDetail(_ name: String) -> String {
    "\(name) leaves this pitch and cannot join it again. Anyone else can still join with the link."
  }
  /// How each level plays (the web's `BOT_PLAYS`): the bot sheet's line, and with `more`
  /// the Add a bot rows'.
  public static let botPlays: [String: (line: String, more: String?)] = [
    "beginner": ("Tosses its kubbs and misses plenty.", "Good for learning."),
    "club": ("Hits its share and drops its kubbs in loose groups.", nil),
    "pro": ("Rarely misses. Drops tight groups.", "Bring your best."),
  ]
  public static let botLevels = [("beginner", "Beginner"), ("club", "Club"), ("pro", "Pro")]
  public static func levelWord(_ level: String) -> String {
    botLevels.first { $0.0 == level }?.1 ?? (level == "kid" ? "Kid" : level.capitalized)
  }
  /// "Club Bot" (the web's `botLevelName`).
  public static func botName(_ level: String) -> String {
    "\(botLevels.first { $0.0 == level }?.1 ?? "Club") Bot"
  }
}
