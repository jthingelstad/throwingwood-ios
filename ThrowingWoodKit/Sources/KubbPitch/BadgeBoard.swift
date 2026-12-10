import Foundation
import KubbEngine

// The Badges board (Throwing Wood 2.1.2; the design's Badges board), the web's
// src/ui/badges-board.js and the moment's parts of src/ui/badge-moment.js: every badge
// with its coin, its pips and the way to its next level. The rules and counts are the
// engine's (`badges.list`) and the api's (`account/badges`); this only arranges them.

/// One badge as the engine lists it (`badges.list`).
public struct BadgeDef: Sendable, Equatable {
  public let id, family, name: String
  public let words: String?
  /// What Beginner, Club and Pro take (nil: the engine names none).
  public let levels: [Int?]
}

/// The engine's `badges.list`: the badges in its order, its families and their names.
public struct BadgeList: Sendable, Equatable {
  public let badges: [BadgeDef]
  public let families: [String]
  public let familyNames: [String: String]

  public init(badges: [BadgeDef], families: [String], familyNames: [String: String]) {
    self.badges = badges
    self.families = families
    self.familyNames = familyNames
  }

  public static func read(_ node: JSONNode) -> BadgeList {
    let defs: [BadgeDef] = (node["badges"]?.items ?? []).compactMap { d in
      guard let id = d["id"]?.string, let family = d["family"]?.string else { return nil }
      return BadgeDef(
        id: id, family: family, name: d["name"]?.string ?? id, words: d["words"]?.string,
        levels: Badges.levels.map { d["levels"]?[$0]?.int })
    }
    var names: [String: String] = [:]
    for (k, v) in node["familyNames"]?.members ?? [] { if let s = v.string { names[k] = s } }
    let families = (node["families"]?.items ?? []).compactMap(\.string)
    return BadgeList(badges: defs, families: families, familyNames: names)
  }

  /// The list from an engine with badges (2.1 and later), or nil.
  public static func of(_ engine: Engine) -> BadgeList? {
    guard let raw = try? engine.call("badges.list", json: "{}"), let node = try? JSONNode.parse(raw),
      node["badges"]?.kind == .array
    else { return nil }
    return read(node)
  }
}

/// One badge on the board: what it is, and where a player stands on it.
public struct BoardBadge: Sendable, Equatable, Identifiable {
  public let id, family, name: String
  public let words: String?
  public let levels: [Int?]
  public let count: Int
  /// 0 not yet, 1 Beginner, 2 Club, 3 Pro.
  public let level: Int
  /// When each level came (the api's seconds), by level name.
  public let earned: [String: Double]
}

/// The way from a badge's level to its next: "12 of 20 to Club".
public struct BadgeProgress: Sendable, Equatable {
  /// 0 to 100.
  public let pct: Int
  /// The next level's name ("club"), nil at Pro.
  public let next: String?
  public let toNext: String?
  public let more: String?
}

public struct BadgeBoard: Sendable, Equatable {
  public struct Family: Sendable, Equatable, Identifiable {
    public let id, name: String
    public let badges: [BoardBadge]
  }
  public let badges: [BoardBadge]
  /// Levels earned, and of how many (three a badge).
  public let levels, of: Int
  /// Badges with a count or a level.
  public let started: Int
  public let families: [Family]

  /// The board from the engine's list and what a player is known to have, with the days
  /// each level came.
  public init(list: BadgeList, known: [String: BadgeCount], earned: [String: [String: Double]] = [:]) {
    let badges = list.badges.map { d -> BoardBadge in
      let had = known[d.id] ?? BadgeCount(0, 0)
      // a level once shown never goes (the api's rule): the higher of the two
      let level = max(had.level, Badges.reached(d.levels, had.count))
      return BoardBadge(
        id: d.id, family: d.family, name: d.name, words: d.words, levels: d.levels, count: had.count, level: level,
        earned: earned[d.id] ?? [:])
    }
    self.badges = badges
    levels = badges.reduce(0) { $0 + $1.level }
    of = badges.count * 3
    started = badges.filter { $0.count > 0 || $0.level > 0 }.count
    let order = list.families.isEmpty ? badges.map(\.family).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } } : list.families
    families = order.compactMap { f in
      let these = badges.filter { $0.family == f }
      return these.isEmpty ? nil : Family(id: f, name: (list.familyNames[f] ?? f).uppercased(), badges: these)
    }
  }

  public func badge(_ id: String) -> BoardBadge? { badges.first { $0.id == id } }

  /// The badges whose newest level came last, newest first.
  public func newest(_ n: Int = 4) -> [BoardBadge] {
    struct Row { let b: BoardBadge; let t: Double; let i: Int }
    var rows: [Row] = []
    for (i, b) in badges.enumerated() where b.level > 0 {
      rows.append(Row(b: b, t: b.earned.values.max() ?? 0, i: i))
    }
    rows.sort { x, y in
      if x.t != y.t { return x.t > y.t }
      if x.b.level != y.b.level { return x.b.level > y.b.level }
      return x.i < y.i
    }
    return rows.prefix(n).map(\.b)
  }

  /// ALSO CLOSER: the `n` badges this match did not change that are nearest their next level.
  public func alsoCloser(_ changes: [BadgeChange], _ n: Int = 2) -> [(badge: BoardBadge, way: BadgeProgress)] {
    let changed = Set(changes.map(\.id))
    var rows: [(badge: BoardBadge, way: BadgeProgress, i: Int)] = []
    for (i, b) in badges.enumerated() where !changed.contains(b.id) && b.level < 3 && b.count > 0 {
      let way = BadgeBoard.progress(b)
      if way.toNext != nil { rows.append((b, way, i)) }
    }
    rows.sort { a, b in a.way.pct != b.way.pct ? a.way.pct > b.way.pct : a.i < b.i }
    return rows.prefix(n).map { (badge: $0.badge, way: $0.way) }
  }

  /// The way from this level to the next; a Pro badge has none.
  public static func progress(_ b: BoardBadge) -> BadgeProgress {
    if b.level >= 3 { return BadgeProgress(pct: 100, next: nil, toNext: nil, more: nil) }
    let next = Badges.levels[b.level]
    guard let at = b.levels[b.level] else { return BadgeProgress(pct: 0, next: next, toNext: nil, more: nil) }
    let from = b.level == 0 ? 0 : (b.levels[b.level - 1] ?? 0)
    let span = max(1, at - from)
    let pct = max(0, min(100, Int((100 * Double(b.count - from) / Double(span)).rounded())))
    return BadgeProgress(
      pct: pct, next: next, toNext: BadgeWords.toNext(b.count, at, next), more: BadgeWords.more(max(0, at - b.count), next))
  }

  /// The change a card leads with: the highest level reached, the first of those.
  public static func topChange(_ changes: [BadgeChange]) -> BadgeChange? {
    var best: BadgeChange?
    var bestLevel = -2
    for c in changes {
      let l = Badges.levels.firstIndex(of: c.to) ?? -1
      if l > bestLevel { best = c; bestLevel = l }
    }
    return best
  }
}

/// The board's and the moment's words, the web's BADGE_TEXT and MOMENT_TEXT.
public enum BadgeWords {
  public static let title = "Badges"
  public static let done = "DONE"
  public static let back = "BADGES"
  public static let all = "ALL BADGES"
  public static let row = "BADGES"
  public static let notYet = "Not yet"
  public static let reached = "Reached"
  public static let allThree = "All three levels"
  public static let none = "No badges yet. Play a match to start one."
  public static let newLevel = "NEW LEVEL"
  public static let newLevels = "NEW LEVELS"
  public static let closer = "ALSO CLOSER"
  public static let signIn = "SIGN IN TO KEEP THESE"

  public static func levels(_ n: Int, of: Int) -> String { "\(n) of \(of) levels" }
  public static func started(_ n: Int, of: Int) -> String { "\(n) of \(of) badges started" }
  public static func toNext(_ n: Int, _ at: Int, _ level: String) -> String {
    "\(n) of \(at) to \(Badges.levelNames[level] ?? level)"
  }
  public static func more(_ n: Int, _ level: String) -> String { "\(n) more to \(Badges.levelNames[level] ?? level)" }
  /// "Beginner", or "Not yet" for no level.
  public static func level(_ level: Int) -> String {
    level > 0 ? Badges.levelNames[Badges.levels[level - 1]] ?? "" : notYet
  }
  /// "Double · Club"
  public static func title(_ name: String, _ level: String) -> String { "\(name) · \(Badges.levelNames[level] ?? level)" }
  /// "Your 20th double."
  public static func nth(_ n: Int, _ unit: String) -> String { "Your \(ordinal(n)) \(unit)." }
  /// "The bar starts again toward Pro."
  public static func again(_ level: String) -> String { "The bar starts again toward \(Badges.levelNames[level] ?? level)." }

  public static func ordinal(_ n: Int) -> String {
    let t = n % 100
    let s = (11...13).contains(t) ? "th" : ["th", "st", "nd", "rd"].indices.contains(n % 10) ? ["th", "st", "nd", "rd"][n % 10] : "th"
    return "\(n)\(s)"
  }

  /// What each badge counts, one and many (the web's BADGE_UNITS, until the engine
  /// carries them; docs/CLIENT.md "Badges").
  public static let units: [String: (String, String)] = [
    "double": ("double", "doubles"), "triple": ("triple", "triples"), "firstBase": ("match", "matches"),
    "eightMetres": ("kubb", "kubbs"), "kingsEnd": ("win", "wins"), "cleanTurn": ("turn", "turns"),
    "tightDrill": ("drill", "drills"), "played": ("match", "matches"), "winner": ("win", "wins"),
    "comeback": ("comeback", "comebacks"), "winStreak": ("in a row", "in a row"), "beatPro": ("win", "wins"),
    "fullPitch": ("game", "games"), "regular": ("game", "games"), "threeCountries": ("match", "matches"),
    "host": ("game", "games"), "rivals": ("game", "games"), "kubbNight": ("night", "nights"),
    "allScenes": ("scene", "scenes"), "everySurface": ("surface", "surfaces"), "yearOfKubb": ("season", "seasons"),
  ]

  /// "25 doubles", "1 double", or the number alone for a badge with no words.
  public static func count(_ id: String, _ n: Int) -> String {
    guard let u = units[id] else { return "\(n)" }
    return "\(n) \(n == 1 ? u.0 : u.1)"
  }

  /// "Reached 21 Nov" from the api's seconds; "Reached" without a day.
  public static func reachedOn(_ seconds: Double?) -> String {
    guard let seconds, seconds.isFinite, seconds > 0 else { return reached }
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_GB")
    f.dateFormat = "d MMM"
    return "\(reached) \(f.string(from: Date(timeIntervalSince1970: seconds)))"
  }
}
