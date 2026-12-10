import Foundation
import Testing

@testable import KubbPitch

// HOLLER's lists are the web's docs/MULTIPLAYER.md "What the iPhone app mirrors" (its
// src/net/hollers.json, web 1.67.0), in that order, exactly.
@Suite(.serialized) struct HollerTests {
  /// The web's src/net/hollers.json as web 1.67.0 serves it.
  static let webFile = """
    {
      "groups": [
        {"id": "cheers", "name": "Cheers",
         "phrases": ["NICE!", "NICE STICK!", "HOLY COW!", "LIGHTS OUT!", "YOU CAN DO IT!", "NEXT ONE!"]},
        {"id": "groans", "name": "Groans", "phrases": ["OOH!", "UNLUCKY", "OH NO!", "TICKLED IT!", "SO CLOSE!"]},
        {"id": "calls", "name": "Calls",
         "phrases": ["TOK!", "DOUBLE!", "WOODPILE!", "IN THE BASKET!", "EIGHT METER!", "KING SHOT!"]},
        {"id": "banter", "name": "Banter", "phrases": ["WOOD ON WOOD!", "NO PRESSURE", "WATCH THIS", "TOO EASY"]}
      ],
      "emoji": ["🎯", "🔥", "🎉", "😮", "😬", "😅", "😭", "😏", "😂", "👀", "👑", "🪵"],
      "lobby": ["READY!", "ONE MORE?", "GOOD GAME!", "HANG ON"],
      "moments": {
        "kubb": ["NICE STICK!", "🔥", "WOOD ON WOOD!"],
        "double": ["DOUBLE!", "HOLY COW!", "🎉"],
        "miss": ["SO CLOSE!", "TICKLED IT!", "😬"],
        "king": ["KING SHOT!", "LIGHTS OUT!", "👑"],
        "tight": ["WOODPILE!", "IN THE BASKET!", "🎯"]
      },
      "retired": ["CHERRY PICKED!", "KNOCKERHEAD!", "SHORT PORCH!"]
    }
    """

  @Test func theListsAreTheWebsInItsOrder() {
    #expect(Holler.list == .bundled)
    #expect(Holler.groups.map(\.name) == ["Cheers", "Groans", "Calls", "Banter"])
    #expect(Holler.groups.map(\.id) == ["cheers", "groans", "calls", "banter"])
    #expect(
      Holler.groups.map(\.phrases) == [
        ["NICE!", "NICE STICK!", "HOLY COW!", "LIGHTS OUT!", "YOU CAN DO IT!", "NEXT ONE!"],
        ["OOH!", "UNLUCKY", "OH NO!", "TICKLED IT!", "SO CLOSE!"],
        ["TOK!", "DOUBLE!", "WOODPILE!", "IN THE BASKET!", "EIGHT METER!", "KING SHOT!"],
        ["WOOD ON WOOD!", "NO PRESSURE", "WATCH THIS", "TOO EASY"],
      ])
    #expect(Holler.phrases.count == 21)
    #expect(Holler.emoji == ["🎯", "🔥", "🎉", "😮", "😬", "😅", "😭", "😏", "😂", "👀", "👑", "🪵"])
    // each emoji one scalar, no variation selector, and each has a spoken name
    #expect(Holler.emoji.map { $0.unicodeScalars.map(\.value) } == [
      [0x1F3AF], [0x1F525], [0x1F389], [0x1F62E], [0x1F62C], [0x1F605],
      [0x1F62D], [0x1F60F], [0x1F602], [0x1F440], [0x1F451], [0x1FAB5],
    ])
    #expect(Set(Holler.emojiNames.keys) == Set(Holler.emoji))
    #expect(Holler.lobby == ["READY!", "ONE MORE?", "GOOD GAME!", "HANG ON"])
    #expect(Holler.retired == ["CHERRY PICKED!", "KNOCKERHEAD!", "SHORT PORCH!"])
    #expect(Holler.retired.allSatisfy { !Holler.phrases.contains($0) }, "a retired word is never on the sheet")
    // the 1.0.0 shouts are all still on it, so the App Store build and this one agree
    #expect(["NICE!", "OOH!", "TOK!", "UNLUCKY"].allSatisfy(Holler.phrases.contains))
  }

  @Test func theMomentsAreTheWebsThreeEach() {
    #expect(Holler.moment(.kubb) == [.phrase("NICE STICK!"), .emoji("🔥"), .phrase("WOOD ON WOOD!")])
    #expect(Holler.moment(.double) == [.phrase("DOUBLE!"), .phrase("HOLY COW!"), .emoji("🎉")])
    #expect(Holler.moment(.miss) == [.phrase("SO CLOSE!"), .phrase("TICKLED IT!"), .emoji("😬")])
    #expect(Holler.moment(.king) == [.phrase("KING SHOT!"), .phrase("LIGHTS OUT!"), .emoji("👑")])
    #expect(Holler.moment(.tight) == [.phrase("WOODPILE!"), .phrase("IN THE BASKET!"), .emoji("🎯")])
    #expect(Holler.Moment.allCases.allSatisfy { Holler.moment($0).allSatisfy(Holler.offered) })
  }

  /// The web's momentKind and MOMENT_WORDS (src/net/hollers.js).
  @Test func aLandedThrowSaysWhatItDid() {
    #expect(Holler.momentKind(flag: "1 DOWN", king: false, inkast: false) == .kubb)
    #expect(Holler.momentKind(flag: "2 DOWN", king: false, inkast: false) == .double)
    #expect(Holler.momentKind(flag: "5 DOWN", king: false, inkast: false) == .double)
    #expect(Holler.momentKind(flag: "MISS", king: false, inkast: false) == .miss)
    #expect(Holler.momentKind(flag: "MISS", king: true, inkast: false) == .king)
    #expect(Holler.momentKind(flag: nil, king: false, inkast: true) == .tight)
    #expect(Holler.momentKind(flag: "1 DOWN", king: true, inkast: true) == .king, "the king first")
    for none in ["HELICOPTER", "1 DOWN!", "DOWN", "", "miss"] {
      #expect(Holler.momentKind(flag: none, king: false, inkast: false) == nil, "\(none)")
    }
    #expect(Holler.momentKind(flag: nil, king: false, inkast: false) == nil)
    #expect(Holler.kicker(.kubb, thrower: "Brave Birch") == "BRAVE BIRCH KNOCKED ONE DOWN")
    #expect(Holler.kicker(.double, thrower: "Brave Birch") == "BRAVE BIRCH KNOCKED DOWN MORE THAN ONE")
    #expect(Holler.kicker(.miss, thrower: "Brave Birch") == "BRAVE BIRCH MISSED")
    #expect(Holler.kicker(.king, thrower: "Brave Birch") == "BRAVE BIRCH HIT THE KING")
    #expect(Holler.kicker(.tight, thrower: "Brave Birch") == "BRAVE BIRCH THREW ONE IN")
    #expect(Holler.kicker(.miss, thrower: nil) == "MISSED")
  }

  @Test func theCastIsAPhraseOrAnEmojiNeverBoth() {
    #expect(Holler.Piece.phrase("TOK!").payload.ascii == #"{"t":"shout","w":"TOK!"}"#)
    // the wire is ASCII JSON: the emoji goes as its surrogate pair
    let e = Holler.Piece.emoji("🪵").payload.ascii
    #expect(e == #"{"t":"shout","e":"\ud83e\udeb5"}"#)
  }

  /// A receiver reads only a listed `w` (the sheet's, the lobby's or a retired one), else a
  /// listed `e` (the web's hollerOf).
  @Test func aReceiverReadsOnlyTheList() throws {
    func read(_ s: String) throws -> Holler.Piece? { Holler.read(try JSONNode.parse(s)) }
    for w in Holler.phrases + Holler.lobby + Holler.retired {
      #expect(try read(Holler.Piece.phrase(w).payload.ascii) == .phrase(w))
    }
    for e in Holler.emoji {
      #expect(try read(Holler.Piece.emoji(e).payload.ascii) == .emoji(e))
    }
    for dropped in [
      #"{"t":"shout","w":"HELLO"}"#, #"{"t":"shout","w":"nice!"}"#, #"{"t":"shout","w":"NICE! "}"#,
      #"{"t":"shout","w":"🔥"}"#, #"{"t":"shout","e":"NICE!"}"#, #"{"t":"shout","e":"🐐"}"#,
      #"{"t":"shout","e":"🔥\ufe0f"}"#, #"{"t":"shout","w":1}"#, #"{"t":"shout"}"#,
      #"{"t":"aim","w":"NICE!"}"#, #"["shout"]"#,
    ] {
      #expect(try read(dropped) == nil, "\(dropped)")
    }
  }

  /// A retired word is shown when it comes, and never sent.
  @Test func aRetiredWordIsNeverOffered() {
    for w in Holler.retired { #expect(!Holler.offered(.phrase(w)), "\(w)") }
    for w in Holler.phrases + Holler.lobby { #expect(Holler.offered(.phrase(w)), "\(w)") }
    for e in Holler.emoji { #expect(Holler.offered(.emoji(e))) }
    #expect(!Holler.offered(.phrase("HELLO")))
    #expect(!Holler.offered(.emoji("🐐")))
    #expect(Holler.item("🔥") == .emoji("🔥"))
    #expect(Holler.item("TOK!") == .phrase("TOK!"))
  }

  @Test func theServedFileIsReadWhole() throws {
    #expect(HollerList(json: Self.webFile) == .bundled)
    // no retired list is an empty one
    let noRetired = Self.webFile.replacing(/,\s*"retired": \[[^\]]*\]/, with: "")
    #expect(HollerList(json: noRetired)?.retired == [])
    // a key it does not know is left alone
    let more = Self.webFile.replacing(#""lobby":"#, with: #""crowd": ["X"], "lobby":"#)
    #expect(HollerList(json: more) == .bundled)
  }

  @Test func aServedFileNotExactlyTheShapeIsRefused() {
    let bad: [(String, String)] = [
      ("not json", "{"),
      ("an array", "[]"),
      ("no groups", Self.webFile.replacing(#""groups":"#, with: #""gruops":"#)),
      ("no emoji", Self.webFile.replacing(#""emoji":"#, with: #""emojis":"#)),
      ("no lobby", Self.webFile.replacing(#""lobby":"#, with: #""lobbies":"#)),
      ("a moment missing", Self.webFile.replacing(#""tight":"#, with: #""tite":"#)),
      ("two in a moment", Self.webFile.replacing(#"["WOODPILE!", "IN THE BASKET!", "🎯"]"#, with: #"["WOODPILE!", "🎯"]"#)),
      ("a moment off the list", Self.webFile.replacing(#"["DOUBLE!", "HOLY COW!", "🎉"]"#, with: #"["DOUBLE!", "HOLY COW!", "WOW"]"#)),
      ("an empty word", Self.webFile.replacing(#""TOO EASY""#, with: #""""#)),
      ("a number", Self.webFile.replacing(#""TOO EASY""#, with: "7")),
      ("a long word", Self.webFile.replacing(#""TOO EASY""#, with: "\"" + String(repeating: "A", count: 33) + "\"")),
      ("a control character", Self.webFile.replacing(#""TOO EASY""#, with: #""TOO \n EASY""#)),
      ("a line separator", Self.webFile.replacing(#""TOO EASY""#, with: #""TOO \u2028 EASY""#)),
      ("retired not a list", Self.webFile.replacing(#""retired": ["#, with: #""retired": 1, "x": ["#)),
      ("too big", Self.webFile + String(repeating: " ", count: HollerList.maxBytes)),
    ]
    for (why, text) in bad { #expect(HollerList(json: text) == nil, "\(why)") }
  }
}

/// The site's served list (HollerCheck; the web's docs/VERSIONS.md "/hollers.json"). Every
/// fetch is stubbed, and a list taken goes to a box here, never to the app's held one.
@Suite(.serialized) @MainActor struct HollerCheckTests {
  final class Box: @unchecked Sendable { var lists: [HollerList] = [] }
  nonisolated static let served = HollerTests.webFile.replacing(#""TOO EASY""#, with: #""TOO EASY", "SNIPED!""#)

  func store() -> UserDefaults { UserDefaults(suiteName: "hollers-\(UUID().uuidString)")! }

  func check(_ d: UserDefaults, _ box: Box, at t: Date = Date(timeIntervalSince1970: 1_000_000),
    answer: @escaping @Sendable () throws -> Data) -> HollerCheck {
    HollerCheck(
      url: URL(string: "http://127.0.0.1:1/hollers.json")!, store: d, fetch: { _ in try answer() },
      now: { t }, take: { box.lists.append($0) })
  }

  @Test func theAddressIsTheSitesAndOnlyThere() {
    #expect(PitchEndpoints.hollers.path() == "/hollers.json")
    #expect(PitchEndpoints.hollers.deletingLastPathComponent() == PitchEndpoints.site.appending(path: ""))
  }

  @Test func aGoodListIsTakenAndKept() async throws {
    let d = store()
    let box = Box()
    #expect(await check(d, box) { Data(Self.served.utf8) }.ask())
    #expect(box.lists.count == 1)
    #expect(box.lists.first?.groups.last?.phrases.last == "SNIPED!")
    #expect(d.string(forKey: HollerCheck.keptKey) == Self.served)
    // given again at the next launch, before any fetch
    let next = Box()
    check(d, next) { throw URLError(.notConnectedToInternet) }.giveKept()
    #expect(next.lists == box.lists)
  }

  @Test func aFailureOrABadListChangesNothing() async throws {
    let d = store()
    let box = Box()
    #expect(await check(d, box) { throw URLError(.timedOut) }.ask())
    #expect(await check(d, box, at: Date(timeIntervalSince1970: 1_000_000 + UpdateCheck.retry + 1)) {
      Data(#"{"groups":[]}"#.utf8)
    }.ask())
    #expect(box.lists.isEmpty)
    #expect(d.string(forKey: HollerCheck.keptKey) == nil)
  }

  @Test func itAsksAFewTimesADay() async throws {
    let d = store()
    let box = Box()
    let t = Date(timeIntervalSince1970: 1_000_000)
    #expect(await check(d, box, at: t) { Data(Self.served.utf8) }.ask())
    #expect(!(await check(d, box, at: t.addingTimeInterval(60)) { Data(Self.served.utf8) }.ask()))
    #expect(await check(d, box, at: t.addingTimeInterval(UpdateCheck.every + 1)) { Data(Self.served.utf8) }.ask())
  }

  @Test func aBadKeptTextIsDropped() {
    let d = store()
    d.set("{", forKey: HollerCheck.keptKey)
    let box = Box()
    check(d, box) { Data() }.giveKept()
    #expect(box.lists.isEmpty)
    #expect(d.string(forKey: HollerCheck.keptKey) == nil)
  }
}
