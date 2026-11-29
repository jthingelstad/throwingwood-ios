import Foundation
@testable import KubbEngine
import Testing

@testable import KubbPitch
@testable import KubbRenderer

// The app's online screen on the in-process pitch server (Pitch/FakePitch.swift, the
// KubbPitch tests' own, linked here).

@MainActor private final class TestID: MemberIDStore {
  var id: String?
  init(_ id: String) { self.id = id }
  func load() -> String? { id }
  func save(_ id: String) { self.id = id }
}

@MainActor private func soon(_ test: () -> Bool) async throws {
  for _ in 0..<3000 {
    if test() { return }
    try await Task.sleep(for: .milliseconds(2))
  }
  throw PitchError("test-timeout")
}

private func quick() -> PitchClient.Timing {
  var t = PitchClient.Timing()
  t.firstRetry = .milliseconds(2)
  t.retry = .milliseconds(2)
  t.retryMax = .milliseconds(5)
  t.answer = .seconds(600)
  t.ping = .seconds(600)
  return t
}

@Suite @MainActor struct OnlineNamesTests {
  @Test func retiredSharedSceneRefusesTheBoardWithTheEnginesExplanation() async throws {
    let fake = FakePitch()
    let online = try OnlinePitch(
      url: URL(string: "ws://127.0.0.1:1")!, link: try #require(PitchLink(fake.code)), create: true,
      name: "Brave Birch", appVersion: "0.0-test", store: TestID("Host_Member"), timing: quick(),
      defaults: UserDefaults(suiteName: "scene-\(UUID().uuidString)")!, factory: fake.factory)
    defer { online.close() }
    online.connect()
    try await soon { online.stage == .lobby && online.isHost }
    try await online.team("A")
    try await soon { online.canStart }
    #expect(try await online.start(seed: 42, at: JSONText(#"{"year":2026,"month":11,"day":17,"hour":12,"min":0}"#)))
    try await soon { online.stage == .match }
    let accepted = try #require(fake.match)
    let snapshot = try JSONNode.parse(accepted.snap)
    let opts = try #require(snapshot["opts"])
    let retired = PitchController.with(opts, [("scene", .string("retired-test"))])
    let incoming = PitchController.with(snapshot, [("opts", retired)]).ascii
    try online.controller.engines.newest.run("""
      local previous = tw.shared.api.calls.optionRows
      function tw.shared.api.calls.optionRows(a)
        if a.scene == "retired-test" then return tw.web.json.object {unavailable="This old scene is unavailable."} end
        return previous(a)
      end
      """, name: "=retiredSnapshot")
    let doc = try JSONNode.parse(fake.doc)
    let header = try #require(doc["match"])
    let number = JS.int(accepted.n + 1)
    fake.doc = PitchController.with(doc, [("n", number), ("match", PitchController.with(header, [("n", number)]))]).json
    fake.startAs("Member_X1", meta: accepted.meta, h: accepted.h, snap: incoming)
    try await soon { online.stage == .sceneUnavailable("This old scene is unavailable.") }
    #expect(!online.controller.mayAct && !online.board.acceptsInput)
    #expect(online.displayedHash == accepted.h)
    try await online.rematch()
    try await soon { online.stage == .lobby }
  }

  /// Codex's sequence: a watch-only match on an engine this build does not carry, whose
  /// snapshot is the forgery (`save.game.teams.A.name` typed), is refused by the board's
  /// strict door; a later refresh of the pitch (someone joins) keeps "Cannot show this
  /// match" for that match, and the lobby lets it go.
  @Test func aWatchOnlyForgedMatchStaysRefusedThroughARefresh() async throws {
    let fake = FakePitch()
    let host = try PitchController(
      pitch: PitchClient(
        url: URL(string: "ws://127.0.0.1:1")!, pitch: fake.code, appVersion: "0.0-test",
        store: TestID("Host_Member"), timing: quick(), factory: fake.factory),
      engines: EngineShelf(appVersion: "0.0-test"))
    defer { host.close() }
    host.connect()
    try await host.pitch.ready()
    try await host.joinTeam("A")
    #expect(try await host.start(seed: 5, at: JSONText(#"{"year":2026,"month":11,"day":17,"hour":12,"min":0}"#)))

    let online = try OnlinePitch(
      url: URL(string: "ws://127.0.0.1:1")!, link: try #require(PitchLink(fake.code)), create: false,
      name: "Brave Birch", appVersion: "0.0-test", store: TestID("Watch_Member"), timing: quick(),
      defaults: UserDefaults(suiteName: "online-\(UUID().uuidString)")!, factory: fake.factory)
    defer { online.close() }
    online.connect()
    try await soon { online.stage == .match }

    // the next match: on 0.9 (not carried here), its snapshot the forgery
    var d = try JSONSerialization.jsonObject(with: Data(fake.match!.snap.utf8)) as! [String: Any]
    var save = d["save"] as! [String: Any], game = save["game"] as! [String: Any]
    var teams = game["teams"] as! [String: Any], a = teams["A"] as! [String: Any]
    a["name"] = "Typed Team"
    teams["A"] = a
    game["teams"] = teams
    save["game"] = game
    d["save"] = save
    let forged = String(decoding: try JSONSerialization.data(withJSONObject: d), as: UTF8.self)
    let meta = PitchController.with(
      try JSONNode.parse(fake.match!.meta), [("engine", .string("0.9")), ("version", .string("0.9.0"))]
    ).json
    fake.startAs("Member_X1", meta: meta, h: fake.match!.h, snap: forged)
    try await soon { online.controller.state == .versionMismatch && online.stage == .namesRefused }

    // a refresh of the pitch: another member joins
    let guest = try PitchClient(
      url: URL(string: "ws://127.0.0.1:1")!, pitch: fake.code, appVersion: "0.0-test",
      store: TestID("Guest_Member"), timing: quick(), factory: fake.factory)
    defer { guest.close() }
    guest.connect()
    try await guest.ready()
    try await soon { online.pitch.members.count == 3 }
    try await Task.sleep(for: .milliseconds(50))
    #expect(online.stage == .namesRefused)
    // back to the lobby: the refusal was that match's alone
    let n = try #require(try JSONNode.parse(host.pitch.document)["match"]?["n"]?.int)
    #expect(try await host.reduce("backToLobby", fields: [("n", .int(n))]))
    try await soon { online.stage == .lobby }
  }
}

/// The lobby's rows are the engine's card for the room's scene (engine 0.14,
/// `optionRows`): Scene first, Surface only where the scene leaves one, no Kubbs row (the
/// scene decides the set; the web's HIDDEN_ROWS). Every write names the scene, so the
/// pitch holds the ground and the set to it.
@Suite @MainActor struct LobbyRowsTests {
  @Test func theLobbyIsTheScenesCard() async throws {
    let fake = FakePitch()
    let online = try OnlinePitch(
      url: URL(string: "ws://127.0.0.1:1")!, link: try #require(PitchLink(fake.code)), create: true,
      name: "Brave Birch", appVersion: "0.0-test", store: TestID("Host_Member"), timing: quick(),
      defaults: UserDefaults(suiteName: "lobby-\(UUID().uuidString)")!, factory: fake.factory)
    defer { online.close() }
    online.connect()
    try await soon { online.stage == .lobby && online.isHost && !online.optionRows.isEmpty }
    #expect(online.optionRows.map(\.id) == ["scene", "computer", "opening", "togo", "raising", "wind"])
    #expect(online.optionRows.first { $0.id == "computer" }?.choices.first?.first == "kid")
    // the throw to go is on for a new pitch (engine 1.4.0; the engine's absent is off)
    try await soon { online.options["togo"] == "on" }
    #expect(OnlinePitch.hiddenRows == ["set"])
    #expect(online.options["set"] == "classic")
    // a set the scene does not allow is held to the scene's
    try await online.option("set", "usa")
    try await Task.sleep(for: .milliseconds(50))
    #expect(online.options["set"] == "classic")
    // the Tournament brings the USA set, Black & White a Surface row
    try await online.option("scene", "tournament")
    try await soon { online.options["scene"] == "tournament" }
    #expect(online.options["set"] == "usa" && online.options["surface"] == "grass")
    try await online.option("scene", "bw")
    try await soon { online.optionRows.map(\.id).contains("surface") }
    #expect(online.optionRows.map(\.id) == ["scene", "surface", "computer", "opening", "togo", "raising", "wind"])
    try await online.option("surface", "snow")
    try await soon { online.options["surface"] == "snow" }
    #expect(online.options["scene"] == "bw" && online.options["set"] == "classic")
    #expect(!online.optionRows.map(\.id).contains("set"))
  }

  /// Simulate a negotiated engine retiring an existing lobby selection before
  /// its next start. The client must use the engine's reason and its replacements.
  @Test func retiredLobbyCarriesItsReasonThroughStartAndReplacement() async throws {
    let fake = FakePitch()
    fake.doc = JSONText(#"{"settings":{"scene":"minnesota"}}"#)
    let online = try OnlinePitch(
      url: URL(string: "ws://127.0.0.1:1")!, link: try #require(PitchLink(fake.code)), create: true,
      name: "Brave Birch", appVersion: "0.0-test", store: TestID("Host_Member"), timing: quick(),
      defaults: UserDefaults(suiteName: "lobby-\(UUID().uuidString)")!, factory: fake.factory)
    defer { online.close() }
    let engine = online.controller.engines.newest
    // Supply the option card and startCheck contract on carried engines from
    // before 1.8 too. All document changes, lineup and START use the real pitch.
    try engine.run("""
      local calls = tw.shared.api.calls
      local rows, options, check = calls.optionRows, calls.optionsOf, calls.startCheck
      local reason = "This test scene is unavailable."
      function calls.optionRows(a)
        if a.scene ~= "minnesota" then return rows(a) end
        local row = rows({scene = "day"}).rows[1]
        for i = #row[3], 1, -1 do
          if row[3][i][1] == "minnesota" then table.remove(row[3], i) end
        end
        return tw.web.json.object {scene = a.scene, rows = { row }, unavailable = reason}
      end
      function calls.optionsOf(a)
        local v = options(a)
        if a.doc.settings and a.doc.settings.scene == "minnesota" then v.scene = "minnesota" end
        return v
      end
      function calls.startCheck(a)
        assert(a.doc and a.doc.settings, "START must pass the current lobby document")
        if a.doc.settings.scene == "minnesota" then return tw.web.json.object {ok=false, why="scene", text=reason} end
        return check(a)
      end
      """, name: "=retiredScene")
    online.connect()
    try await soon { online.stage == .lobby && online.isHost && online.engineLine != nil }
    try await online.team("A")
    try await soon { online.roster["A"]?.count == 1 }
    let reason = "This test scene is unavailable."
    #expect(online.engineLine == reason && !online.canStart)
    #expect(online.optionRows.map(\.id) == ["scene"])
    #expect(online.optionRows[0].choices.contains { $0.first == "day" })
    #expect(!online.optionRows[0].choices.contains { $0.first == "minnesota" })
    let now = JSONText(#"{"year":2026,"month":11,"day":17,"hour":12,"min":0}"#)
    #expect(try await !online.start(seed: 42, at: now))
    #expect(online.note == reason)
    #expect(SceneUnavailable.inSnapshot(#"{"opts":{"scene":"minnesota"}}"#, on: engine)?.message == reason)
    try await online.option("scene", "day")
    try await soon { online.engineLine == nil && online.canStart }
    #expect(try await online.start(seed: 42, at: now))
  }

  /// The person's throw (engine 1.3) goes in the member's presence (`me.throw`) and shows
  /// on its lobby line; a change is told to the pitch at once.
  @Test func theLobbyShowsEachPlayersThrow() async throws {
    let fake = FakePitch()
    let online = try OnlinePitch(
      url: URL(string: "ws://127.0.0.1:1")!, link: try #require(PitchLink(fake.code)), create: true,
      name: "Brave Birch", throw: "hard", appVersion: "0.0-test", store: TestID("Host_Member"),
      timing: quick(), defaults: UserDefaults(suiteName: "lobby-\(UUID().uuidString)")!, factory: fake.factory)
    defer { online.close() }
    online.connect()
    try await soon { online.stage == .lobby && online.members.contains { $0.you } }
    #expect(online.throwLevel == "hard")
    try await soon { online.members.first { $0.you }?.throwLevel == "hard" }
    online.profile(throw: "easy")
    #expect(online.members.first { $0.you }?.throwLevel == "easy")
    online.profile(throw: "pro")  // a computer's level is never a person's throw
    #expect(online.throwLevel == "easy")
  }
}
