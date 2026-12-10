import Foundation

// HOLLER, the preset words and emoji a player sends to everyone on the pitch (2.1.2, the
// design's Hollers board).
//
// The source is the web's src/net/hollers.json (docs/MULTIPLAYER.md, "What the iPhone app
// mirrors"), served at /hollers.json (docs/VERSIONS.md "/hollers.json"). `HollerList.bundled`
// is the app's copy of it, in that order, exactly, and `HollerTests` pins it word for word.
// The site's file, when fetched and whole (`HollerCheck`), replaces it on this device, so a
// new word reaches the app without an update. Everything reads the list held (`Holler`):
// the sheet, the moment row, the lobby, the sender (`PitchController.shout`) and the
// receiver (`OnlinePitch`).
//
// On the wire a phrase is the cast `{ "t": "shout", "w": "<phrase>" }` and an emoji
// `{ "t": "shout", "e": "<emoji>" }` with no `w`. A receiver shows one only when it is
// exactly a member of the list held (the sheet's phrases, the lobby's, or a retired one an
// older app still sends) and drops anything else without a word, so no text a player could
// write ever reaches a screen (docs/DISTRIBUTION.md).

/// The whole list: the sheet's groups, the emoji, the lobby's four, the moment row's three
/// for each kind of throw, and the retired words (shown when received, never offered).
public struct HollerList: Sendable, Equatable {
  public struct Group: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let phrases: [String]
    public init(id: String, name: String, phrases: [String]) {
      self.id = id
      self.name = name
      self.phrases = phrases
    }
  }
  public let groups: [Group]
  public let emoji: [String]
  public let lobby: [String]
  /// Each moment's three, as the file writes them: a phrase or an emoji.
  public let moments: [Holler.Moment: [String]]
  public let retired: [String]

  /// The web's src/net/hollers.json as this build was made (web 1.67.0).
  public static let bundled = HollerList(
    groups: [
      Group(
        id: "cheers", name: "Cheers",
        phrases: ["NICE!", "NICE STICK!", "HOLY COW!", "LIGHTS OUT!", "YOU CAN DO IT!", "NEXT ONE!"]),
      Group(id: "groans", name: "Groans", phrases: ["OOH!", "UNLUCKY", "OH NO!", "TICKLED IT!", "SO CLOSE!"]),
      Group(
        id: "calls", name: "Calls",
        phrases: ["TOK!", "DOUBLE!", "WOODPILE!", "IN THE BASKET!", "EIGHT METER!", "KING SHOT!"]),
      Group(id: "banter", name: "Banter", phrases: ["WOOD ON WOOD!", "NO PRESSURE", "WATCH THIS", "TOO EASY"]),
    ],
    emoji: ["🎯", "🔥", "🎉", "😮", "😬", "😅", "😭", "😏", "😂", "👀", "👑", "🪵"],
    lobby: ["READY!", "ONE MORE?", "GOOD GAME!", "HANG ON"],
    moments: [
      .kubb: ["NICE STICK!", "🔥", "WOOD ON WOOD!"],
      .double: ["DOUBLE!", "HOLY COW!", "🎉"],
      .miss: ["SO CLOSE!", "TICKLED IT!", "😬"],
      .king: ["KING SHOT!", "LIGHTS OUT!", "👑"],
      .tight: ["WOODPILE!", "IN THE BASKET!", "🎯"],
    ],
    retired: ["CHERRY PICKED!", "KNOCKERHEAD!", "SHORT PORCH!"])

  public init(
    groups: [Group], emoji: [String], lobby: [String], moments: [Holler.Moment: [String]], retired: [String]
  ) {
    self.groups = groups
    self.emoji = emoji
    self.lobby = lobby
    self.moments = moments
    self.retired = retired
  }

  /// The most text a served list may be (it is a few hundred bytes).
  public static let maxBytes = 64 * 1024
  /// The longest word or emoji a served list may hold.
  static let maxWord = 32

  /// A served /hollers.json, read whole, or nil for anything not exactly the list's shape:
  /// `groups` (each an `id`, a `name` and its `phrases`), `emoji`, `lobby`, `moments` (all
  /// five kinds, three each, every one a phrase or an emoji of the list) and `retired`
  /// (may be absent). Every word is short, one line, with no control characters. Keys it
  /// does not know are left alone.
  public init?(json text: String) {
    guard text.utf8.count <= Self.maxBytes,
      let o = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any],
      let gs = o["groups"] as? [[String: Any]], !gs.isEmpty,
      let emoji = Self.words(o["emoji"]), !emoji.isEmpty,
      let lobby = Self.words(o["lobby"]),
      let ms = o["moments"] as? [String: Any]
    else { return nil }
    var groups: [Group] = []
    for g in gs {
      guard let id = g["id"] as? String, Self.ok(id), let name = g["name"] as? String, Self.ok(name),
        let phrases = Self.words(g["phrases"]), !phrases.isEmpty
      else { return nil }
      groups.append(Group(id: id, name: name, phrases: phrases))
    }
    let retired = o["retired"] == nil ? [] : Self.words(o["retired"])
    guard let retired else { return nil }
    let offered = Set(groups.flatMap(\.phrases) + emoji)
    var moments: [Holler.Moment: [String]] = [:]
    for kind in Holler.Moment.allCases {
      guard let three = Self.words(ms[kind.rawValue]), three.count == 3, three.allSatisfy(offered.contains)
      else { return nil }
      moments[kind] = three
    }
    self.init(groups: groups, emoji: emoji, lobby: lobby, moments: moments, retired: retired)
  }

  private static func words(_ v: Any?) -> [String]? {
    guard let a = v as? [Any] else { return nil }
    var out: [String] = []
    for x in a {
      guard let s = x as? String, ok(s) else { return nil }
      out.append(s)
    }
    return out
  }
  private static func ok(_ s: String) -> Bool {
    !s.isEmpty && s.count <= maxWord
      && !s.unicodeScalars.contains { $0.properties.generalCategory == .control || $0 == "\u{2028}" || $0 == "\u{2029}" }
  }
}

public enum Holler {
  /// What a landed throw did, for the moment row (the web's `momentKind`).
  public enum Moment: String, Sendable, CaseIterable {
    case kubb, double, miss, king, tight
  }

  /// The list held: the bundled one until a served list is taken (`HollerCheck`).
  public static var list: HollerList { held.value }
  /// Takes a served list for every screen from now on (`HollerCheck` alone).
  public static func hold(_ list: HollerList) { held.value = list }

  public static var groups: [HollerList.Group] { list.groups }
  public static var emoji: [String] { list.emoji }
  /// Between games, in the lobby only: READY!, ONE MORE?, GOOD GAME!, HANG ON.
  public static var lobby: [String] { list.lobby }
  /// No longer offered, still shown when an older app sends one.
  public static var retired: [String] { list.retired }
  /// The sheet's phrases, in its order.
  public static var phrases: [String] { list.groups.flatMap(\.phrases) }

  /// What VoiceOver reads for each emoji (the sheet's buttons and a received one).
  public static let emojiNames: [String: String] = [
    "🎯": "Bullseye", "🔥": "Fire", "🎉": "Party", "😮": "Wow", "😬": "Yikes",
    "😅": "Phew", "😭": "Crying", "😏": "Smirk", "😂": "Laughing", "👀": "Eyes",
    "👑": "Crown", "🪵": "Wood",
  ]

  /// The Crowd line's label (shown in capitals, after 👀) and its count of watchers (the
  /// web's HOLLER_TEXT `crowd` and `watching`).
  public static let crowdWord = "Crowd"
  public static func watching(_ n: Int) -> String { "\(n) watching" }

  /// The moment row's kicker after the thrower's name: "BRAVE BIRCH KNOCKED ONE DOWN".
  public static let momentWords: [Moment: String] = [
    .kubb: "KNOCKED ONE DOWN",
    .double: "KNOCKED DOWN MORE THAN ONE",
    .miss: "MISSED",
    .king: "HIT THE KING",
    .tight: "THREW ONE IN",
  ]

  /// The moment row's three for a kind, as hollers.
  public static func moment(_ kind: Moment) -> [Piece] { (list.moments[kind] ?? []).map(item) }

  /// The moment row's kicker: the thrower's name in capitals and what the throw did.
  public static func kicker(_ kind: Moment, thrower: String?) -> String {
    [thrower?.uppercased(), momentWords[kind]].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
  }

  /// What a landed throw did (the web's `momentKind`, src/net/hollers.js): the king fell
  /// (a king burst not taken back), a kubb thrown in (the recording's marker), two or more
  /// down, one down, or a miss; nil for anything else (a helicopter, a ruling, a throw to
  /// go). `flag` is the engine's result flag ("N DOWN", "MISS", "HELICOPTER").
  public static func momentKind(flag: String?, king: Bool, inkast: Bool) -> Moment? {
    if king { return .king }
    if inkast { return .tight }
    if let flag, let m = flag.wholeMatch(of: /(\d+) DOWN/), let n = Int(m.1) { return n >= 2 ? .double : .kubb }
    if flag == "MISS" { return .miss }
    return nil
  }

  /// An entry of the list ("NICE STICK!" or "🔥") as a holler.
  public static func item(_ x: String) -> Piece {
    emoji.contains { same($0, x) } ? .emoji(x) : .phrase(x)
  }

  /// One holler: a phrase or an emoji, always one of the list's own.
  public enum Piece: Sendable, Hashable {
    case phrase(String)
    case emoji(String)

    public var text: String {
      switch self {
      case .phrase(let w), .emoji(let w): w
      }
    }
    public var isEmoji: Bool { if case .emoji = self { true } else { false } }

    /// The cast's payload.
    public var payload: JS {
      switch self {
      case .phrase(let w): .object([("t", .string("shout")), ("w", .string(w))])
      case .emoji(let e): .object([("t", .string("shout")), ("e", .string(e))])
      }
    }
  }

  /// A phrase that is shown, when `w` is exactly one of the list's (unicode scalar for
  /// scalar): the sheet's, the lobby's or a retired one.
  public static func listedPhrase(_ w: String) -> Piece? {
    let l = list
    return (l.groups.flatMap(\.phrases) + l.lobby + l.retired).contains { same($0, w) } ? .phrase(w) : nil
  }
  public static func listedEmoji(_ e: String) -> Piece? {
    emoji.contains { same($0, e) } ? .emoji(e) : nil
  }
  /// A holler this app may send: the sheet's phrases, the lobby's and the emoji. A retired
  /// word is never sent.
  public static func offered(_ piece: Piece) -> Bool {
    switch piece {
    case .emoji(let e): listedEmoji(e) != nil
    case .phrase(let w): (phrases + lobby).contains { same($0, w) }
    }
  }

  /// A received cast, read as the web's `hollerOf` (src/net/hollers.js): `t` "shout" and
  /// a `w` that is exactly one of the shown phrases, else an `e` that is exactly one of the
  /// emoji. Anything else is nil and is dropped silently.
  public static func read(_ d: JSONNode) -> Piece? {
    guard d.kind == .object, d["t"]?.string == "shout" else { return nil }
    if let w = d["w"]?.string, let p = listedPhrase(w) { return p }
    if let e = d["e"]?.string, let p = listedEmoji(e) { return p }
    return nil
  }

  private static func same(_ a: String, _ b: String) -> Bool {
    a.unicodeScalars.elementsEqual(b.unicodeScalars)
  }

  private static let held = Held()
  private final class Held: @unchecked Sendable {
    private let lock = NSLock()
    private var list = HollerList.bundled
    var value: HollerList {
      get { lock.withLock { list } }
      set { lock.withLock { list = newValue } }
    }
  }
}

/// The Crowd line (2.1.2, the crowd hollers; the web's `CrowdLine`, src/ui/holler.js): the
/// watchers' newest two hollers, each for 6 s, and how many watch, in one line at the head
/// of the pops: "👀 CROWD Jolly Pine: HOLY COW! · Witty Elm 🎉 · 2 watching". A watcher's
/// holler is never a pop over the players' names. Shown while one is fresh.
public struct CrowdLine: Equatable, Sendable {
  /// One watcher's holler: their name, what they said, their member id and when (ms).
  public struct Said: Equatable, Sendable {
    public let name: String
    public let piece: Holler.Piece
    public let from: String?
    public let at: Int
    public init(name: String, piece: Holler.Piece, from: String?, at: Int) {
      self.name = name
      self.piece = piece
      self.from = from
      self.at = at
    }
    /// "Jolly Pine: HOLY COW!", or "Witty Elm 🎉".
    public var text: String { piece.isEmoji ? "\(name) \(piece.text)" : "\(name): \(piece.text)" }
    /// What VoiceOver reads: "Witty Elm: Party".
    public var spoken: String {
      "\(name): " + (piece.isEmoji ? Holler.emojiNames[piece.text] ?? piece.text : piece.text)
    }
  }
  /// A holler's time in the line, and the most shown (the web's hollerTune `crowdMs`,
  /// `crowdShown`).
  public static let shownMs = 6000, most = 2

  public private(set) var said: [Said] = []
  /// How many watch (connected observers), said after the hollers.
  public var watching = 0
  public init(said: [Said] = [], watching: Int = 0) {
    self.said = said
    self.watching = watching
  }

  public var isEmpty: Bool { said.isEmpty }
  public mutating func add(_ s: Said) {
    said.append(s)
    if said.count > Self.most { said.removeFirst(said.count - Self.most) }
  }
  /// The hollers older than 6 s gone; whether any went.
  @discardableResult public mutating func prune(now: Int) -> Bool {
    let n = said.count
    said.removeAll { now - $0.at >= Self.shownMs }
    return said.count != n
  }
  /// A muted member's go at once.
  public mutating func drop(from id: String) { said.removeAll { $0.from == id } }
  public mutating func clear() { said = [] }

  /// After the label: "Jolly Pine: HOLY COW! · Witty Elm 🎉 · 2 watching".
  public var text: String {
    (said.map(\.text) + (watching > 0 ? [Holler.watching(watching)] : [])).joined(separator: " · ")
  }
  /// The whole line as read aloud: "Crowd. Jolly Pine: HOLY COW!. Witty Elm: Party. 2 watching".
  public var spoken: String {
    ([Holler.crowdWord] + said.map(\.spoken) + (watching > 0 ? [Holler.watching(watching)] : []))
      .joined(separator: ". ")
  }
}
