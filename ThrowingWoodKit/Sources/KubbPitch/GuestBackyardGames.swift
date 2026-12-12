import Foundation

/// A guest's Backyard games of today (the 3.0 polish's Games board, Jamie, 2026-12-11:
/// "games played as this guest move to the new account"; the web's
/// src/net/guest-games.js, its `device` kind). Each solo game this device finished signed
/// out today is kept here only, shown on Your games as the guest's list, and sent once
/// someone signs in (`POST game` with the session, the same `g` a signed-in player's game
/// sends), so the api keeps it for the account. Then the list is forgotten.
///
/// At most `mostKept` a day; a game whose `g` is over `messageMost` bytes is shown but
/// not kept to send. Pitch games stay with their own claim (Your games' SIGN IN).
public struct GuestBackyardGame: Codable, Hashable, Sendable {
  /// When it ended (epoch ms).
  public let at: Int
  /// From the player's side; nil when no side won.
  public let won: Bool?
  /// The other side by name (bots: "Club Bot").
  public let vs: [String]
  /// The player's own side's bots by name.
  public let with: [String]
  public let scene: String?
  /// The match's last hash: the same game is kept once.
  public let key: String?
  /// The `g` to send, as ASCII JSON text; nil when it was too big to keep.
  public let message: String?

  public init(at: Int, won: Bool?, vs: [String], with: [String], scene: String?, key: String?, message: String?) {
    (self.at, self.won, self.vs, self.with, self.scene, self.key) =
      (at, won, Self.names(vs), Self.names(with), scene, key)
    self.message = message.flatMap { $0.utf8.count > GuestBackyardGames.messageMost ? nil : $0 }
  }

  /// Names as the web keeps them: trimmed, at most 40 characters, at most six.
  static func names(_ xs: [String]) -> [String] {
    Array(
      xs.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        .map { String($0.prefix(40)) }.prefix(6))
  }

  /// As a Your games row: "Backyard", the result, "vs Club Bot".
  public var row: PlayedGame {
    PlayedGame(
      tag: nil, at: at, kind: .device, won: won,
      with: with.map { PlayedGame.Person(name: $0) }, vs: vs.map { PlayedGame.Person(name: $0) }, scene: scene)
  }
}

public struct GuestBackyardGames {
  public static let mostKept = 8
  public static let messageMost = 300 * 1024
  static let key = "guestBackyardGames"

  let defaults: UserDefaults
  let calendar: Calendar
  public init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
    (self.defaults, self.calendar) = (defaults, calendar)
  }

  private func all() -> [GuestBackyardGame] {
    guard let data = defaults.data(forKey: Self.key),
      let list = try? JSONDecoder().decode([GuestBackyardGame].self, from: data)
    else { return [] }
    return list.filter { $0.at >= 0 }
  }

  /// Today's (this device's day), newest first.
  public func today(now: Date = Date()) -> [GuestBackyardGame] {
    all().filter { calendar.isDate(Date(timeIntervalSince1970: Double($0.at) / 1000), inSameDayAs: now) }
      .sorted { $0.at > $1.at }
  }

  /// After a guest's game ends: first in the list, today's only. A game is kept once
  /// ever (by its key, remembered apart from the list): its end card shown again, after
  /// midnight or after the list went with a sign-in, neither redates nor brings it back.
  public func keep(_ game: GuestBackyardGame, now: Date = Date()) {
    if let key = game.key {
      var seen = defaults.stringArray(forKey: Self.seenKey) ?? []
      if seen.contains(key) { return }
      seen.append(key)
      defaults.set(Array(seen.suffix(64)), forKey: Self.seenKey)
    }
    let same = { (x: GuestBackyardGame) in game.key != nil ? x.key == game.key : x.at == game.at }
    let list = [game] + today(now: now).filter { !same($0) }
    save(Array(list.prefix(Self.mostKept)))
  }
  static let seenKey = "guestBackyardSeen"

  public func forget() { defaults.removeObject(forKey: Self.key) }

  private func save(_ list: [GuestBackyardGame]) {
    if let data = try? JSONEncoder().encode(list) { defaults.set(data, forKey: Self.key) }
  }

  /// Signed in now: which of today's pitch games ("<code>#<n>") to claim. Each is tried
  /// once a day, whether the claim comes to anything or not (the web forgets them once
  /// sent), so a session restored at every launch does not claim again.
  public func takePitchClaims(_ keys: [String], now: Date = Date()) -> [String] {
    let day = Self.dayStamp(now, calendar)
    var tried = defaults.string(forKey: Self.claimDayKey) == day ? defaults.stringArray(forKey: Self.claimedKey) ?? [] : []
    let fresh = keys.filter { !tried.contains($0) }
    tried += fresh
    defaults.set(day, forKey: Self.claimDayKey)
    defaults.set(Array(tried.suffix(64)), forKey: Self.claimedKey)
    return fresh
  }
  static let claimedKey = "guestPitchClaimed"
  static let claimDayKey = "guestPitchClaimedDay"
  static func dayStamp(_ d: Date, _ c: Calendar) -> String {
    let p = c.dateComponents([.year, .month, .day], from: d)
    return "\(p.year ?? 0)-\(p.month ?? 0)-\(p.day ?? 0)"
  }

  /// Signed in now: today's games, each to be sent once. The list is forgotten here,
  /// before any is sent, so nothing goes twice (the web's `sendGuestGames`); a game that
  /// fails is dropped all the same.
  public func takeToSend(now: Date = Date()) -> [GuestBackyardGame] {
    let list = today(now: now)
    if !list.isEmpty { forget() }
    return list
  }
}
