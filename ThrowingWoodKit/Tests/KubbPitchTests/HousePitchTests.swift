import Foundation
import KubbEngine
import Testing

@testable import KubbPitch

/// House pitches and pitch names (2.1; PROTOCOL.md section 4b, the engine's docs/PITCH.md
/// "Pitch names"): a busy copy's `house` frame sends the client on, and the names come
/// from the engine alone.
@Suite @MainActor struct HousePitchTests {
  /// `{ t: "house", go }` before any `joined`: nothing joined, the client closed for good,
  /// `houseGo` the next copy (the web's pitch-client.js onHouse).
  @Test func aBusyHouseCopySendsTheClientOn() async throws {
    let socket = MockTransport()
    let pitch = try makeClient({ _ in socket }, code: "kubbhaus2cub")
    defer { pitch.close() }
    pitch.connect()
    try await eventually { socket.sent.contains { $0["t"]?.string == "join" } }
    socket.push(#"{"t":"house","go":"kubbhaus2cub24","why":"playing"}"#)
    try await eventually { pitch.status == .closed }
    #expect(pitch.houseGo == "kubbhaus2cub24")
    #expect(!pitch.isJoined && socket.closed)
  }

  /// Only a well formed `go`, to another code, before the join is taken.
  @Test func aHouseFrameOutOfShapeIsIgnored() async throws {
    let socket = MockTransport()
    let pitch = try makeClient({ _ in socket }, code: "kubbhaus2cub")
    defer { pitch.close() }
    pitch.connect()
    try await eventually { socket.sent.contains { $0["t"]?.string == "join" } }
    socket.push(#"{"t":"house","go":"NOT A CODE"}"#)
    socket.push(#"{"t":"house","go":"kubbhaus2cub"}"#)
    try await Task.sleep(for: .milliseconds(50))
    #expect(pitch.houseGo == nil && pitch.status != .closed)
  }

  /// An observer is never sent on (PROTOCOL.md 4b): a frame that says so is ignored.
  @Test func anObserverIsNeverSentOn() async throws {
    let socket = MockTransport()
    let pitch = try makeClient({ _ in socket }, observing: true, code: "kubbhaus2cub")
    defer { pitch.close() }
    pitch.connect()
    try await eventually { socket.sent.contains { $0["t"]?.string == "join" } }
    socket.push(#"{"t":"house","go":"kubbhaus2cub24"}"#)
    try await Task.sleep(for: .milliseconds(50))
    #expect(pitch.houseGo == nil)
  }

  @Test func theHousesNamesAreTheEngines() throws {
    let engine = try Engine(appVersion: "0.0-test")
    let names = PitchNaming.houseNames(engine)
    #expect(Set(names.keys) == ["beginner", "club", "pro"])
    #expect(names.values.allSatisfy { !$0.isEmpty })
    // a house pitch's document shows its fixed name, whatever else it holds
    let doc = try JSONNode.parse(#"{"v":1,"house":{"level":"club","name":null},"pitchName":"Typed Words"}"#)
    #expect(PitchNaming.houseLevel(doc) == "club")
    #expect(PitchNaming.shown(engine, doc: doc) == names["club"])
    #expect(PitchNaming.houseLevel(try JSONNode.parse(#"{"house":{"level":"kid"}}"#)) == nil)
  }

  /// A spun name passes the engine's check, and from 3.0 a typed one of the right shape does
  /// (the api vouches for its words); anything else never shows; the name goes into a
  /// lobby's document but never a house pitch's or a started one's.
  @Test func aPitchNameIsSpunCheckedAndKept() throws {
    let engine = try Engine(appVersion: "0.0-test")
    let spun = try #require(PitchNaming.spin(engine, scene: "beach", seed: 7))
    #expect(PitchNaming.passes(engine, spun.name))
    #expect(PitchNaming.passes(engine, "Mean Words"))  // typed, engine 3.0.1
    #expect(!PitchNaming.passes(engine, "Mean@Words"))
    let again = PitchNaming.spinNew(engine, scene: "beach", before: spun.name, seed: { 11 })
    #expect(again != nil && again != spun.name)
    #expect(PitchNaming.shown(engine, doc: try JSONNode.parse(#"{"pitchName":"Mean@Words"}"#)) == nil)
    let lobby = try JSONNode.parse(#"{"v":1,"teams":{"A":[],"B":[]},"started":false,"pitchName":"Old"}"#)
    let named = try #require(PitchNaming.with(engine, lobby: lobby, name: spun.name))
    let read = try JSONNode.parse(named)
    #expect(read["pitchName"]?.string == spun.name && read["teams"] != nil)
    // shown only when typed (web #408): a spun name is never shown
    #expect(PitchNaming.shown(engine, doc: read) == nil && !PitchNaming.isShown(engine, spun.name))
    #expect(PitchNaming.isShown(engine, "Mean Words"))
    #expect(PitchNaming.with(engine, lobby: read, name: spun.name) == nil, "nothing changes")
    let house = try JSONNode.parse(#"{"v":1,"house":{"level":"pro"}}"#)
    #expect(PitchNaming.with(engine, lobby: house, name: spun.name) == nil)
    let started = try JSONNode.parse(#"{"v":1,"started":true}"#)
    #expect(PitchNaming.with(engine, lobby: started, name: spun.name) == nil)
  }
}
