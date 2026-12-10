import Foundation
import Testing

@testable import KubbPitch

/// What a tag names (3.0; the web's src/net/tags.js `tagApi` and src/ui/tag-page.js):
/// each kind read as strictly, and every refusal its one outcome.
@Suite @MainActor struct TagLookupTests {
  let base = URL(string: "http://127.0.0.1:8798/api/")!

  func api(_ fake: FakeAccountAPI) -> AccountAPI {
    AccountAPI(base: base, appVersion: "3.0.0", session: MemoryAccountSession(), fetch: fake.fetch)
  }

  @Test func aPlayerIsTheirPublicCard() async throws {
    let fake = FakeAccountAPI()
    fake.answers["GET /api/tag/K7QM3RXT"] = .init(
      body: ##"{"kind":"player","tag":"#K7QM3RXT","player":{"tag":"#K7QM3RXT","name":"Salty Moss","king":"beach","country":"SE","badges":{"double":[21,2],"bad":[1,9]},"pitches":["Kelp Cove"]}}"##)
    let out = await api(fake).lookUpTag("#k7qm3rxt")
    guard case .found(.player(let card)) = out else { Issue.record("\(out)"); return }
    #expect(card.name == "Salty Moss" && card.country == "SE" && card.tag == "#K7QM3RXT")
    #expect(card.badges == ["double": BadgeCount(21, 2)] && card.pitches == ["Kelp Cove"])
    #expect(fake.requests.first?.url?.path == "/api/tag/K7QM3RXT")
  }

  @Test func aPitchCarriesItsCodeOnlyToJoin() async throws {
    let fake = FakeAccountAPI()
    fake.answers["GET /api/tag/P2TCH9KV"] = .init(
      body: ##"{"kind":"pitch","pitch":{"tag":"#P2TCH9KV","name":"Kelp Cove","scene":"beach","mode":"open","games":27,"join":true,"code":"abcdefghjkmn","players":[{"name":"Jolly Pine","king":"snow","games":14,"tag":"#J0LLYP1N"},{"name":"Brave Birch","games":9,"tag":"#BRAVEB2C"}]}}"##)
    fake.answers["GET /api/tag/NVTE2NKZ"] = .init(
      body: ##"{"kind":"pitch","pitch":{"tag":"#NVTE2NKZ","name":"Salty Dock","mode":"invite","games":3,"join":false}}"##)
    guard case .found(.pitch(let open, let join)) = await api(fake).lookUpTag("P2TCH9KV") else {
      Issue.record("open"); return
    }
    #expect(open.name == "Kelp Cove" && open.games == 27 && join == "abcdefghjkmn")
    // "#J0LLYP1N" has a 0 and a 1: no tag; the other is one
    #expect(open.players.map(\.tag) == [nil, "#BRAVEB2C"])
    guard case .found(.pitch(let invite, let none)) = await api(fake).lookUpTag("#NVTE2NKZ") else {
      Issue.record("invite"); return
    }
    #expect(invite.name == "Salty Dock" && invite.code == "" && none == nil && invite.tag == "#NVTE2NKZ")
  }

  @Test func aGameNamesItsPlayersAndPitchNeverACode() async throws {
    let fake = FakeAccountAPI()
    fake.answers["GET /api/tag/G4MEZ7WX"] = .init(
      body: ##"{"kind":"game","game":{"tag":"#G4MEZ7WX","n":3,"at":1765400000000,"sealed":true,"pitch":{"tag":"#P2TCH9KV","name":"Kelp Cove"},"result":{"winner":"B","turn":14,"computer":{"level":"club"},"teams":{"A":"Brave Birch","B":"Computer"}},"players":[{"side":"A","name":"Brave Birch","tag":"#BRAVEB2C"},{"side":"B","name":"Computer","bot":true},{"side":"A","name":null,"tag":null}],"expired":false},"replay":{"v":1}}"##)
    guard case .found(.game(let g)) = await api(fake).lookUpTag("G4MEZ7WX") else { Issue.record("game"); return }
    #expect(g.n == 3 && g.winner == "B" && g.turn == 14 && g.botLevel == "club" && g.replay && !g.expired)
    #expect(g.pitch?.name == "Kelp Cove" && g.pitch?.tag == "#P2TCH9KV")
    #expect(g.players.map(\.bot) == [false, true, false] && g.players[2].name == nil)
    #expect(TagWords.line(g, timeZone: TimeZone(identifier: "UTC")!) == "Game 3 · 14 turns · 10 Dec 2025")
  }

  @Test func everyRefusalIsItsOneOutcome() async {
    let fake = FakeAccountAPI()
    // nothing: CloudFront's HTML 404
    fake.answers["GET /api/tag/K7QM3RXT"] = .init(status: 404, body: "<html>not here</html>")
    fake.answers["GET /api/tag/M4RS8BTQ"] = .init(status: 429, body: #"{"error":"slow-down","message":"no"}"#)
    fake.answers["GET /api/tag/P2TCH9KV"] = .init(status: 503, body: #"{"error":"accounts-off","message":"no"}"#)
    fake.answers["GET /api/tag/G4MEZ7WX"] = .init(body: #"{"kind":"thing"}"#)
    let a = api(fake)
    #expect(await a.lookUpTag("K7QM3RXT") == .none)
    #expect(await a.lookUpTag("M4RS8BTQ") == .slow)
    #expect(await a.lookUpTag("P2TCH9KV") == .off)
    #expect(await a.lookUpTag("G4MEZ7WX") == .failed)
    #expect(await a.lookUpTag("SH4R3DXY") == .none, "any 404 is read by its status")
    let asked = fake.requests.count
    #expect(await a.lookUpTag("not a tag") == .none)
    #expect(fake.requests.count == asked, "a tag that is not one asks nothing")
  }
}
