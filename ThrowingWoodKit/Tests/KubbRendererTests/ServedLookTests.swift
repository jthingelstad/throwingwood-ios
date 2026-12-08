import Foundation
import Testing

@testable import KubbEngine
@testable import KubbPitch
@testable import KubbRenderer

/// How the game looks, served (ServedLook.swift, KubbPitch Look.swift; the web's
/// docs/VERSIONS.md "/look.json", "What the Apple apps mirror"). Every fetch is stubbed,
/// every store a fresh suite, every wood engine a new one: the app's own (WoodEngine.shared)
/// and its colours read once a launch are never touched.
@Suite(.serialized) @MainActor struct ServedLookTests {
  func store() -> UserDefaults { UserDefaults(suiteName: "served-look-\(UUID().uuidString)")! }

  /// A served look made by the engine itself from a part (look.make), as the site makes it.
  static func made(_ over: String) throws -> String {
    let wood = WoodEngine(store: UserDefaults(suiteName: "served-look-maker-\(UUID().uuidString)")!)
    let json = try wood.call("look.make", ["over": over])
    let answer = try #require(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    #expect(answer["ok"] as? Bool == true, "\(answer["why"] ?? "")")
    let look = try #require(answer["look"])
    return String(decoding: try JSONSerialization.data(withJSONObject: look), as: UTF8.self)
  }

  static let darkDay = #"{"scenes":{"day":{"ground":{"pitch":1193046}}},"sets":{"usa":{"head":65280}}}"#

  func dayPitch(_ wood: WoodEngine) throws -> Int {
    let json = try wood.call("wood.palette", ["scene": "day"])
    let node = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
    let ground = (node?["palette"] as? [String: Any])?["ground"] as? [String: Any]
    return try #require(ground?["pitch"] as? Int)
  }

  @Test func theKeptLookIsGivenToTheWoodEngineAsItIsMade() throws {
    let s = store()
    let look = try Self.made(Self.darkDay)
    s.set(look, forKey: LookCheck.keptKey)
    let wood = WoodEngine(store: s)
    #expect(try dayPitch(wood) == 0x123456)
    let sets = try wood.call("wood.sets", [:])
    #expect(sets.contains(#""head":65280"#))
    // and without one, the bundled look
    #expect(try dayPitch(WoodEngine(store: store())) == 0x5fa43c)
  }

  @Test func aKeptLookTheEngineRefusesIsDroppedAndTheBundledLookHolds() throws {
    let s = store()
    // a look from a newer engine: a scene this one does not have
    s.set(#"{"format":1,"scenes":{"forest":{}},"hash":"00000000"}"#, forKey: LookCheck.keptKey)
    #expect(try dayPitch(WoodEngine(store: s)) == 0x5fa43c)
    #expect(s.string(forKey: LookCheck.keptKey) == nil, "dropped")
    s.set("not json", forKey: LookCheck.keptKey)
    #expect(try dayPitch(WoodEngine(store: s)) == 0x5fa43c)
    #expect(s.string(forKey: LookCheck.keptKey) == nil)
  }

  @Test func aFetchedLookIsKeptOnlyWhenTheEngineWouldTakeIt() async throws {
    let wood = WoodEngine(store: store())
    let good = try Self.made(Self.darkDay)
    var forged = good
    forged = forged.replacingOccurrences(of: "1193046", with: "1193047")
    var t = Date(timeIntervalSince1970: 1_000_000)
    for (text, kept) in [("<html>", false), (forged, false), (good, true)] {
      let s = store()
      let check = LookCheck(
        url: URL(string: "https://example.invalid/look.json")!, store: s,
        fetch: { _ in Data(text.utf8) }, now: { t }, takes: { ServedLook.takes($0, on: wood) })
      #expect(await check.ask())
      #expect((s.string(forKey: LookCheck.keptKey) == text) == kept, "\(text.prefix(20))")
      t += 1
    }
    // the check changed nothing in the engine that answered it
    #expect(try dayPitch(wood) == 0x5fa43c)
  }

  @Test func theCheckAsksAFewTimesADayAndNeverOverAFailure() async throws {
    let s = store()
    let good = try Self.made(Self.darkDay)
    var t = Date(timeIntervalSince1970: 2_000_000)
    final class Flag: @unchecked Sendable { var on = true }
    let fail = Flag()
    let check = LookCheck(
      url: URL(string: "https://example.invalid/look.json")!, store: s,
      fetch: { _ in if fail.on { throw URLError(.notConnectedToInternet) }; return Data(good.utf8) },
      now: { t }, takes: { _ in true })
    #expect(await check.ask())
    #expect(s.string(forKey: LookCheck.keptKey) == nil, "a failed fetch keeps nothing")
    t += 60
    #expect(!(await check.ask()), "30 minutes after a failed ask")
    t += UpdateCheck.retry
    fail.on = false
    #expect(await check.ask())
    #expect(s.string(forKey: LookCheck.keptKey) == good)
    t += 60 * 60
    #expect(!(await check.ask()), "fresh for 6 hours")
    t += UpdateCheck.every
    #expect(await check.ask())
  }

  @Test func tooLongIsRefusedUnread() async throws {
    let s = store()
    let check = LookCheck(
      url: URL(string: "https://example.invalid/look.json")!, store: s,
      fetch: { _ in Data(repeating: 32, count: LookCheck.maxBytes + 1) }, now: Date.init,
      takes: { _ in Issue.record("asked the engine"); return true })
    #expect(await check.ask())
    #expect(s.string(forKey: LookCheck.keptKey) == nil)
  }

  @Test func theLookIsServedFromTheSite() {
    #expect(PitchEndpoints.look.lastPathComponent == "look.json")
  }
}
