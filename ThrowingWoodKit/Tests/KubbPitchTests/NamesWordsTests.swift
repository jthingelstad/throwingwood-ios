import Foundation
import Testing

@testable import KubbEngine
@testable import KubbPitch

/// The site's served name words (NamesWords.swift, ServedNames.swift; the web's
/// docs/VERSIONS.md "/names-words.json", "What the Apple apps mirror"). Every fetch is
/// stubbed; the words are a newer release's made here from the engine's own, hashed as
/// names.words hashes them (kubb-engine tests/lua/session/test_names.lua `newer`).
@Suite(.serialized) @MainActor struct NamesWordsTests {
  init() { ServedNames.reset() }

  /// The engine's names.words with "Zelkova" added to the woods, one version on.
  static func newer(_ engine: Engine, hash: String? = nil) throws -> String {
    var text = try engine.call("names.words")
    text = text.replacing(/"hash":"[0-9a-f]{8}",/, with: "")
    let version = try #require(text.firstMatch(of: /"version":([0-9]+)\}$/))
    text = text.replacing(version.0, with: "\"version\":\(Int(version.1)! + 1)}")
    text = text.replacing(#""woods":[""#, with: #""woods":["Zelkova",""#)
    var h: UInt32 = 0x811c_9dc5
    for b in text.utf8 { h = (h ^ UInt32(b)) &* 0x0100_0193 }
    let sum = hash ?? String(format: "%08x", h)
    return String(text.dropLast()) + ",\"hash\":\"\(sum)\"}"
  }

  static let served = "Mighty Zelkova"

  /// names.valid of the served name, on the thread the engine is used on.
  nonisolated static func validHere(_ engine: Engine) -> Bool {
    let answer = try? engine.call("names.valid", json: #"{"kind":"player","text":"Mighty Zelkova"}"#)
    return answer?.contains(#""ok":true"#) == true
  }

  func valid(_ engine: Engine) -> Bool { Names(engine: engine).valid(.player, Self.served).ok }

  func store() -> UserDefaults { UserDefaults(suiteName: "names-words-\(UUID().uuidString)")! }

  @Test func anEngineAliveTakesTheWordsAndANewOneIsGivenThem() throws {
    let alive = try Engine(appVersion: "0.0-test")
    #expect(alive.features.contains("servedNames"))
    #expect(!valid(alive))
    let words = try Self.newer(alive)
    #expect(ServedNames.give(words))
    #expect(valid(alive), "the engine alive took them")
    let later = try Engine(appVersion: "0.0-test")
    #expect(valid(later), "an engine made later is given them as it starts")
    // generation keeps the bundled words
    #expect(try Names(engine: later, seed: { 42 }).roll(.player)?.text == "Midsummer Myrtle")
    ServedNames.reset()
  }

  /// An engine made on a queue of its own is given the words as it starts, there, and never
  /// called from the main thread after (Codex on #192: the home match's engine).
  @Test func anEngineMadeOffTheMainThreadIsNeverCalledFromIt() async throws {
    let words = try Self.newer(try Engine(appVersion: "0.0-test"))
    let before = try await Task.detached { Held(try Engine(appVersion: "0.0-test")) }.value
    #expect(ServedNames.give(words))
    let stale = await Task.detached { Self.validHere(before.engine) }.value
    #expect(!stale, "not given the newer words from the main thread")
    let fresh = try await Task.detached { Self.validHere(try Engine(appVersion: "0.0-test")) }.value
    #expect(fresh, "the next one starts with them")
    ServedNames.reset()
  }

  @Test func wordsAnEngineRefusesChangeNothing() throws {
    let engine = try Engine(appVersion: "0.0-test")
    let good = try Self.newer(engine)
    #expect(ServedNames.give(good))
    #expect(!ServedNames.give(try Self.newer(engine, hash: "00000000")))
    #expect(valid(engine), "the words before stay in the engine")
    #expect(ServedNames.text == good, "and are what an engine made later is given")
    #expect(valid(try Engine(appVersion: "0.0-test")))
    ServedNames.reset()
  }

  @Test func theKeptTextIsGivenAtLaunchBeforeTheFetch() async throws {
    let engine = try Engine(appVersion: "0.0-test")
    let words = try Self.newer(engine)
    let d = store()
    d.set(words, forKey: NamesWordsCheck.keptKey)
    let check = NamesWordsCheck(store: d, fetch: { _ in throw URLError(.notConnectedToInternet) })
    check.giveKept()
    #expect(valid(engine))
    // a failed ask changes nothing and shows nothing: the kept words stay
    #expect(await check.ask())
    #expect(valid(engine) && d.string(forKey: NamesWordsCheck.keptKey) == words)
    ServedNames.reset()
  }

  @Test func aGoodAnswerIsTakenAndKept() async throws {
    let engine = try Engine(appVersion: "0.0-test")
    let words = try Self.newer(engine)
    let d = store()
    var clock = Date(timeIntervalSince1970: 1_000_000)
    let asked = Counter()
    let check = NamesWordsCheck(
      store: d,
      fetch: { url in
        #expect(url.absoluteString == "https://throwingwood.com/names-words.json")
        await asked.add()
        return Data(words.utf8)
      }, now: { clock })
    #expect(await check.ask())
    #expect(valid(engine) && d.string(forKey: NamesWordsCheck.keptKey) == words)
    // fresh for 6 hours
    clock += 5 * 3600
    #expect(!(await check.ask()))
    clock += 3600 + 1
    #expect(await check.ask())
    #expect(await asked.n == 2)
    ServedNames.reset()
  }

  @Test func aBadAnswerIsNotKeptAndIsAskedAgainIn30Minutes() async throws {
    let d = store()
    var clock = Date(timeIntervalSince1970: 1_000_000)
    let answers = ["not json", "[1,2]", String(repeating: " ", count: NamesWordsCheck.maxBytes + 1)]
    var i = 0
    for answer in answers {
      let c = NamesWordsCheck(store: d, fetch: { _ in Data(answer.utf8) }, now: { clock }, take: { _ in Issue.record("given"); return true })
      #expect(await c.ask())
      #expect(d.string(forKey: NamesWordsCheck.keptKey) == nil)
      clock += 29 * 60
      #expect(!(await c.ask()), "not again within 30 minutes")
      clock += 60 + 1
      i += 1
    }
    #expect(i == answers.count)
  }

  @Test func wordsAnEngineRefusesAreNotKept() async throws {
    let engine = try Engine(appVersion: "0.0-test")
    let bad = try Self.newer(engine, hash: "00000000")
    let d = store()
    let check = NamesWordsCheck(store: d, fetch: { _ in Data(bad.utf8) })
    #expect(await check.ask())
    #expect(!valid(engine) && d.string(forKey: NamesWordsCheck.keptKey) == nil)
    ServedNames.reset()
  }
}

/// An engine handed between threads one at a time (the test's own queue discipline).
final class Held: @unchecked Sendable {
  let engine: Engine
  init(_ engine: Engine) { self.engine = engine }
}

actor Counter {
  var n = 0
  func add() { n += 1 }
}
