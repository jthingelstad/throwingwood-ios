import Foundation
import KubbPitch

/// The Apple TV's 2.1.2 words (the canvas's Devices board, "Apple TV · start, scene first,
/// watch what's on" and "the lobby, players join from phones"; the Pin board's frame 5;
/// docs/TVOS.md), shared with the iPad's pitch display (`PitchDisplay/`). Here, not in the
/// app, so the kit's tests hold them.
public enum TVHomeWords {
  public static let title = "Throwing Wood"
  public static let host = "START A PITCH HERE"
  public static let playBot = "PLAY A BOT"
  public static let practice = "PRACTICE"
  public static let checkRemote = "CHECK THE REMOTE"
  /// The kiosk's two switches, behind a quiet link beside CHECK THE REMOTE (the board's
  /// home has no room for them).
  public static let settings = "SETTINGS"
  /// The list's head: "PLAYING NOW · WATCH ON THE TV".
  public static func playingNow(screen: String) -> String { "PLAYING NOW · WATCH ON THE \(screen.uppercased())" }
  /// A pitch not on the list (its code read out, or the list switched off).
  public static let watchCode = "WATCH WITH A CODE"
  public static let nothingOn = "Nothing is playing right now. Start a pitch here, or play a bot."
  public static let loading = PlayingNow.looking
  public static let failed = PlayingNow.offline
  /// The scene picker's go button from START A PITCH HERE and PRACTICE (PLAY A BOT's is
  /// SceneWords.play: "PLAY SNOW").
  public static func startOn(_ name: String) -> String { "START ON \(name.uppercased())" }
  public static func practiceOn(_ name: String) -> String { "PRACTICE ON \(name.uppercased())" }
  /// The picker's bot level row, from PLAY A BOT.
  public static let whoYouPlay = "WHO YOU PLAY"

  /// One row of Playing now on the TV: the scene's picture, a name and a line. The TV
  /// watches and never joins, so a pitch with a PIN is left off (it would ask for one).
  public struct Row: Equatable, Identifiable, Sendable {
    public let pitch: String
    public let scene: String
    public let title: String
    public let line: String
    public let house: Bool
    public var id: String { pitch }
    public init(pitch: String, scene: String, title: String, line: String, house: Bool) {
      (self.pitch, self.scene, self.title, self.line, self.house) = (pitch, scene, title, line, house)
    }
  }

  /// A bot side's words in a list: "Club Bots" (the Words board's "<Level> Bot").
  public static func bots(_ level: String?) -> String? {
    guard let level, SeatWords.seatLevels.contains(level) else { return level == "mixed" ? "Bots" : nil }
    return SeatWords.botName(level) + "s"
  }
  /// "3 · 2", the score so far as the board writes it.
  public static func score(_ s: (a: Int, b: Int)?) -> String? { s.map { "\($0.a) · \($0.b)" } }

  /// What Playing now lists on the TV, at most `limit` rows: the games under way first
  /// (no PIN), then each house pitch somebody is on. `/open` names no pitch, so a game is
  /// called by its scene ("Mars", the line "3 · 2"); a house pitch by the engine's house
  /// name ("Park · Club Bots").
  public static func rows(_ list: OpenList, houseNames: [String: String], limit: Int = 4) -> [Row] {
    var out: [Row] = []
    for g in list.watch ?? [] where !g.pin {
      let scene = g.scene.flatMap { id in SceneID.catalogue.contains { $0.id == id } ? id : nil }
      let title = scene.map { SceneID.entry($0).name } ?? PlayingNow.aPitch
      let line = [score(g.score), bots(g.level), PlayingNow.players(g.players)].compactMap { $0 }
      out.append(Row(pitch: g.pitch, scene: scene ?? "day", title: title, line: line.joined(separator: " · "), house: false))
    }
    for h in list.house ?? [] where h.players > 0 || h.playing {
      let title = houseNames[h.level] ?? "\(PlayingNow.level(h.level)) House"
      let line = [SceneID.entry("day").name, bots(h.level)].compactMap { $0 }.joined(separator: " · ")
      out.append(Row(pitch: h.pitch, scene: "day", title: title, line: line, house: true))
    }
    return Array(out.prefix(limit))
  }
  /// The older list (`games`, a server before 2.1, or no 2.1 section sent): each open game.
  public static func rows(older games: [OpenGame], limit: Int = 4) -> [Row] {
    Array(
      games.prefix(limit).map {
        Row(pitch: $0.pitch, scene: "day", title: PlayingNow.aPitch, line: PlayingNow.players($0.players), house: false)
      })
  }
}

/// The TV lobby's words (the Devices board's "Apple TV · the lobby").
public enum TVLobbyBoardWords {
  /// "PITCH ON THIS TV · SNOW"; a watched pitch: "WATCHING ON THIS TV · SNOW".
  public static func kicker(scene: String, screen: String, watching: Bool) -> String {
    (watching ? "WATCHING ON THIS \(screen.uppercased())" : "PITCH ON THIS \(screen.uppercased())") + " · "
      + scene.uppercased()
  }
  public static let start = "START"
  public static let openSeat = "Open seat"
  public static let scan = "Scan to join with your phone"
  public static let guest = "guest"
  public static let host = "host"
  public static let away = "away"
  public static let scene = "SCENE"
  public static let change = "CHANGE"
  public static let leave = "LEAVE PITCH"
  /// The bot that plays a side nobody has taken: "Club Bot" (the engine's empty-side
  /// computer, at the pitch's level), shown before the match as that side's player.
  public static func emptySideBot(_ level: String?) -> String { SeatWords.botName(level) }
}

/// The PIN under the TV's QR code (the Pin board's frame 5): the TV is in the room, so it
/// shows the PIN there; whoever holds the remote may hide it (SHOW PIN / HIDE PIN). The
/// TV never asks anyone for a PIN and has no sign-in. A TV that hosts sets one with ADD A
/// PIN: four numbers it picks (no keyboard), kept in memory only, as every host keeps its
/// own (OnlinePitch `shownPinDigits`).
public enum TVPinWords {
  /// "FROSTY LANTERN · JOIN ON YOUR PHONE", or the second half alone.
  public static func kicker(_ pitchName: String?) -> String {
    (pitchName.map { $0.uppercased() + " · " } ?? "") + "JOIN ON YOUR PHONE"
  }
  /// "PIN 4827".
  public static func pin(_ digits: String) -> String { "PIN \(digits)" }
  public static let hiddenPin = "PIN · · · ·"
  public static let line = "Scan the code, then type the PIN."
  public static let hiddenLine = "Scan the code, then ask for the PIN."
  /// A PIN this TV did not set (another device was host, or this TV joined again).
  public static let notKnown = "This pitch has a PIN. Ask the host."
  public static let show = "SHOW PIN"
  public static let hide = "HIDE PIN"
  public static let add = "ADD A PIN"
  public static let fresh = "NEW PIN"
  public static let clear = "CLEAR PIN"
  public static let addLine = "Anyone new needs the code and a PIN this TV picks. People already here stay."
  /// A pitch this TV watches that asks for a PIN: the TV never types one.
  public static let watchRefused = "This pitch has a PIN. Watch it from a phone."
}

/// The join card's PIN block as the TV shows it: whether the remote has hidden it, and
/// what it reads for the pitch's state now.
public struct TVPinState: Equatable, Sendable {
  /// The remote's SHOW PIN / HIDE PIN; shown by default (the TV is in the room).
  public var shown = true
  public init(shown: Bool = true) { self.shown = shown }

  public enum Block: Equatable, Sendable {
    /// No PIN on this pitch: the card is the QR code and the code alone.
    case none
    /// The pitch has one: its big line ("PIN 4827", or hidden) and the line under it.
    case pin(big: String, line: String)
    /// The pitch has one this TV does not know.
    case unknown(String)
  }
  /// The block for a pitch whose PIN is `on`, with `digits` when this TV set them.
  public func block(on: Bool, digits: String?) -> Block {
    guard on else { return .none }
    guard let digits, PinWords.isPin(digits) else { return .unknown(TVPinWords.notKnown) }
    return shown ? .pin(big: TVPinWords.pin(digits), line: TVPinWords.line) : .pin(big: TVPinWords.hiddenPin, line: TVPinWords.hiddenLine)
  }
  /// SHOW PIN / HIDE PIN, for the host, only while there are digits to show.
  public func toggleTitle(on: Bool, digits: String?) -> String? {
    guard on, let digits, PinWords.isPin(digits) else { return nil }
    return shown ? TVPinWords.hide : TVPinWords.show
  }
  public mutating func toggle() { shown.toggle() }

  /// Four numbers for ADD A PIN and NEW PIN: never the one before, never four alike or a
  /// run (1234, 9876), which a room would guess.
  public static func fresh(not previous: String? = nil, using rng: inout some RandomNumberGenerator) -> String {
    while true {
      let digits = (0..<4).map { _ in String(Int.random(in: 0...9, using: &rng)) }.joined()
      if digits != previous, !guessable(digits) { return digits }
    }
  }
  public static func fresh(not previous: String? = nil) -> String {
    var rng = SystemRandomNumberGenerator()
    return fresh(not: previous, using: &rng)
  }
  static func guessable(_ digits: String) -> Bool {
    let d = digits.compactMap(\.wholeNumberValue)
    guard d.count == 4 else { return true }
    if Set(d).count == 1 { return true }
    let steps = zip(d, d.dropFirst()).map { $1 - $0 }
    return steps.allSatisfy { $0 == 1 } || steps.allSatisfy { $0 == -1 }
  }
}
