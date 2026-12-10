import Foundation
import KubbPitch
import Testing

@testable import KubbRenderer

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

/// A pitch made through the api (3.0, the pitch record; the web's pitch.js `madeWith`):
/// its maker writes the record's scene, who can join and name with the game's options,
/// and the lobby then changes none of them, nor the PIN. A faded pitch is its own card.
@Suite @MainActor struct MadePitchTests {
  private func maker(_ fake: FakePitch, made: PitchMade?, pin: String? = nil) throws -> OnlinePitch {
    try OnlinePitch(
      url: URL(string: "ws://127.0.0.1:1")!, link: try #require(PitchLink(fake.code)), create: true,
      name: "Brave Birch", appVersion: "0.0-test", store: TestID("Host_Member"), timing: quick(),
      defaults: UserDefaults(suiteName: "made-\(UUID().uuidString)")!, factory: fake.factory,
      cards: PitchCards(current: { nil }, renew: { nil }), made: made, madePin: pin)
  }

  @Test func theMakerWritesTheRecordsFields() async throws {
    let fake = FakePitch()
    fake.pin = "4071"  // the record's, as the pitch server writes it
    let online = try maker(fake, made: PitchMade(scene: "beach", open: true, name: "Kelp Cove"), pin: "4071")
    defer { online.close() }
    online.connect()
    try await soon { online.stage == .lobby && online.options["scene"] == "beach" }
    #expect(online.pitchFixed && online.isOpen && online.pitchName == "Kelp Cove")
    #expect(!online.canSpinName, "no SPIN AGAIN on a fixed pitch")
    #expect(fake.links.first?.sent("join").first?["pin"]?.string == "4071", "the maker carries its PIN")
    // the PIN is the record's: shown to its maker, never changed here
    #expect(online.pinOn && online.shownPinDigits == "4071")
    #expect(online.pinRowNote == "Anyone new needs the link and this PIN.")
    #expect(!online.setPin("1234") && fake.pin == "4071")
    // who can join and the scene stay; the game's options change
    try await online.access(open: false)
    try await online.option("scene", "night")
    try await online.option("wind", "light")
    try await soon { online.options["wind"] == "light" }
    #expect(online.isOpen && online.options["scene"] == "beach")
  }

  /// (3.0) A lasting pitch's tag, which the pitch server writes into the document from
  /// the record, shows under its name in the lobby; a pitch with no tag (a Quick Pitch)
  /// and one with no name show none (the web's lobby.js `pitchTagRow`).
  @Test func theLobbyShowsALastingPitchsTag() async throws {
    func lobby(_ doc: String) async throws -> OnlinePitch {
      let fake = FakePitch()
      fake.doc = JSONText(doc)
      let online = try maker(fake, made: nil)
      online.connect()
      try await soon { online.stage == .lobby }
      return online
    }
    let tagged = try await lobby(##"{"settings":{"scene":"beach"},"pitchName":"Kelp Cove","pitchTag":"#K7QM3RXT"}"##)
    #expect(tagged.pitchName == "Kelp Cove" && tagged.pitchTag == "#K7QM3RXT")
    tagged.close()
    let quick = try await lobby(#"{"settings":{"scene":"beach"},"pitchName":"Kelp Cove"}"#)
    #expect(quick.pitchName == "Kelp Cove" && quick.pitchTag == nil)
    quick.close()
    let bad = try await lobby(##"{"settings":{"scene":"beach"},"pitchName":"Kelp Cove","pitchTag":"#K7QM3RX0"}"##)
    #expect(bad.pitchTag == nil, "a tag of the wrong shape is no tag")
    bad.close()
  }

  /// (3.0) A typed card name follows the card each join carries, a card saved or renewed
  /// while the pitch is open included (Codex on PR #242).
  @Test func aTypedCardNameFollowsTheCardEachJoinCarries() async throws {
    func token(_ name: String) -> String {
      let payload = Data(#"{"v":1,"acct":"AAAAAAAAAAAAAAAA","name":"\#(name)","king":"day-king","iat":1,"exp":2}"#.utf8)
        .base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
      return "tw1.\(payload).mac"
    }
    let fake = FakePitch()
    var card = token("Sunny Sam")
    let online = try OnlinePitch(
      url: URL(string: "ws://127.0.0.1:1")!, link: try #require(PitchLink(fake.code)), create: true,
      name: "Brave Birch", appVersion: "0.0-test", store: TestID("Host_Member"), timing: quick(),
      defaults: UserDefaults(suiteName: "typed-\(UUID().uuidString)")!, factory: fake.factory,
      cards: PitchCards(current: { card }, renew: { nil }))
    defer { online.close() }
    online.connect()
    // the last name this member sent, in its join or a `me` frame: a join goes in the
    // engine's generated stand-in until the lobby shows everyone takes typed names
    func lastName() -> String? { fake.links.flatMap { $0.sent }.compactMap { $0["me"]?["name"]?.string }.last }
    // the lobby written (a rejoin to a pitch with none would be a pitch that is gone)
    try await soon { lastName() == "Sunny Sam" && fake.v > 0 }
    card = token("Happy Hal")
    fake.dropAll()
    try await soon { fake.links.count > 1 && lastName() == "Happy Hal" }
    // a generated card name is the device's own: the device's name goes
    card = token("Brave Birch")
    fake.dropAll()
    try await soon { fake.links.count > 2 && lastName() == "Brave Birch" }
  }

  @Test func aFadedPitchSaysSo() async throws {
    let fake = FakePitch()
    fake.faded = ("Kelp Cove", "beach")
    let online = try maker(fake, made: nil)
    defer { online.close() }
    online.connect()
    try await soon { if case .faded = online.stage { true } else { false } }
    #expect(online.stage == .faded(name: "Kelp Cove", scene: "beach"))
  }
}
