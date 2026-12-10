import Foundation
import Testing

@testable import KubbPitch

// The crowd hollers (2.1.2, PROTOCOL.md section 5 "cast"): a revision 3 observer may cast a
// shout and nothing else while the pitch's CROWD_HOLLERS is on, at most one every 2 s; it
// reaches every other revision 3 connection and no revision 2 one. The Crowd line's words
// are the web's (src/ui/holler.js `CrowdLine`).
@Suite @MainActor struct CrowdShoutTests {
  private func client(_ fake: FakePitch, _ id: String, observing: Bool = false, rev3: Bool = true) async throws
    -> PitchController
  {
    let pitch = try makeClient(fake.factory, store: MemoryID(id), observing: observing)
    pitch.speaksCards = rev3
    let p = try PitchController(pitch: pitch, engines: EngineShelf(appVersion: "0.0-test"))
    p.connect()
    try await pitch.ready()
    return p
  }

  @Test func aRevision3WatcherCastsAShoutAndNothingElse() async throws {
    let fake = FakePitch()
    fake.crowdShout = true
    let host = try await client(fake, "Host_0001")
    defer { host.close() }
    let old = try await client(fake, "Old_00001", rev3: false)  // a 2.0 app
    defer { old.close() }
    let w = try await client(fake, "Watcher_01", observing: true)
    defer { w.close() }
    #expect(w.pitch.joinedRevision == 3 && w.mayCrowdHoller)
    // an aim, a frame or anything not a shout is never sent
    #expect(!w.pitch.cast(JSONText(#"{"t":"aim","s":{}}"#)))
    #expect(!w.pitch.cast(JSONText("{}")))
    #expect(w.shout(.phrase("HOLY COW!"), now: 10_000))
    try await eventually { host.lastCast != nil }
    let cast = try JSONNode.parse(try #require(host.lastCast))
    #expect(cast["m"]?.string == "Watcher_01" && cast["d"]?["w"]?.string == "HOLY COW!")
    // at most one each 2 s (the pitch's crowdShoutMs)
    #expect(!w.shout(.emoji("🎉"), now: 11_999))
    try await Task.sleep(for: .milliseconds(40))
    #expect(old.lastCast == nil, "a revision 2 connection never meets a watcher's holler")
    let sent = fake.links(of: "Watcher_01").flatMap(\.sent).filter { $0["t"]?.string == "cast" }
    #expect(sent.allSatisfy { $0["d"]?["t"]?.string == "shout" })
  }

  @Test func offTheCastIsRefusedObserver() async throws {
    let fake = FakePitch()  // CROWD_HOLLERS off, as deployed
    let host = try await client(fake, "Host_0001")
    defer { host.close() }
    let w = try await client(fake, "Watcher_01", observing: true)
    defer { w.close() }
    #expect(w.shout(.phrase("TOK!"), now: 10_000), "the pitch gives no signal before the refusal")
    try await eventually {
      fake.links(of: "Watcher_01").flatMap(\.got).contains {
        $0["t"]?.string == "error" && $0["code"]?.string == "observer" && $0["re"]?.string == "cast"
      }
    }
    #expect(host.lastCast == nil)
  }

  @Test func aRevision2WatcherHasNone() async throws {
    let fake = FakePitch()
    fake.crowdShout = true
    let host = try await client(fake, "Host_0001")
    defer { host.close() }
    let w = try await client(fake, "Watcher_01", observing: true, rev3: false)
    defer { w.close() }
    #expect(!w.mayCrowdHoller)
    #expect(!w.shout(.phrase("NICE!"), now: 10_000))
    #expect(!w.pitch.cast(Holler.Piece.phrase("NICE!").payload.json, all: true))
  }

  @Test func theCrowdLineIsTheWebsWords() {
    var line = CrowdLine()
    #expect(line.isEmpty)
    line.add(.init(name: "Jolly Pine", piece: .phrase("HOLY COW!"), from: "a", at: 1000))
    line.add(.init(name: "Witty Elm", piece: .emoji("🎉"), from: "b", at: 2000))
    line.watching = 2
    #expect(line.text == "Jolly Pine: HOLY COW! · Witty Elm 🎉 · 2 watching")
    #expect(line.spoken == "Crowd. Jolly Pine: HOLY COW!. Witty Elm: Party. 2 watching")
    // the newest two
    line.add(.init(name: "Brave Birch", piece: .phrase("NICE!"), from: "c", at: 3000))
    #expect(line.said.map(\.name) == ["Witty Elm", "Brave Birch"])
    // each for 6 s
    let pruned = line.prune(now: 2000 + CrowdLine.shownMs)
    #expect(pruned)
    #expect(line.said.map(\.name) == ["Brave Birch"])
    line.drop(from: "c")
    #expect(line.isEmpty)
    line.watching = 0
    line.add(.init(name: "Jolly Pine", piece: .phrase("TOK!"), from: "a", at: 0))
    #expect(line.text == "Jolly Pine: TOK!", "no count when none watch")
  }
}
