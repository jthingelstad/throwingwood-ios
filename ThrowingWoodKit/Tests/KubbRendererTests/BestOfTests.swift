import Foundation
@testable import KubbEngine
import Testing

@testable import KubbPitch
@testable import KubbRenderer

// PLAY AGAIN and best of (engine 1.13.1, the web's 1.35.0) on the in-process pitch server:
// two phones, the host on Team A and a guest on Team B.

@MainActor private final class TestID: MemberIDStore {
  var id: String?
  init(_ id: String) { self.id = id }
  func load() -> String? { id }
  func save(_ id: String) { self.id = id }
}

@MainActor private func soon(
  _ test: () -> Bool, _ hint: @autoclosure () -> String = "", line: Int = #line
) async throws {
  for _ in 0..<3000 {
    if test() { return }
    try await Task.sleep(for: .milliseconds(2))
  }
  throw PitchError("test-timeout at line \(line) \(hint())")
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

@Suite @MainActor struct BestOfTests {
  private let at = JSONText(#"{"year":2026,"month":12,"day":4,"hour":12,"min":0,"utcOffset":-360}"#)

  private func phone(_ fake: FakePitch, _ id: String, _ name: String, create: Bool) throws -> OnlinePitch {
    try OnlinePitch(
      url: URL(string: "ws://127.0.0.1:1")!, link: try #require(PitchLink(fake.code)), create: create,
      name: name, appVersion: "0.0-test", store: TestID(id), timing: quick(),
      defaults: UserDefaults(suiteName: "best-of-\(UUID().uuidString)")!, factory: fake.factory)
  }

  /// The host resigns the match on screen: Team B wins it, on both phones. When Team B
  /// opens, its guest throws honestly until the host may act.
  private func hostResigns(_ host: OnlinePitch, _ guest: OnlinePitch) async throws {
    try await soon { host.board.need != nil && guest.board.need != nil }
    for _ in 0..<12 where !host.controller.mayAct {
      try await soon { guest.controller.mayAct || host.controller.mayAct }
      guard guest.controller.mayAct else { break }
      #expect(try await guest.controller.take(try #require(try honestThrow(guest.controller))))
      try await soon {
        host.controller.outstanding.isEmpty && guest.controller.outstanding.isEmpty
          && host.controller.sequence == guest.controller.sequence
      }
    }
    try await soon { host.controller.mayAct }
    // the guest's throws shown on the host's board (paced, a frame at a time)
    for _ in 0..<4000
    where host.displayedSeqForProbe < host.controller.sequence || host.board.playing || !host.board.acceptsInput {
      _ = try host.tick(0.05)
      try await Task.sleep(for: .milliseconds(1))
    }
    try host.board.resign()
    try await soon({ host.board.need?.kind == "over" && guest.board.need?.kind == "over" },
      "host \(host.board.need?.kind ?? "-") guest \(guest.board.need?.kind ?? "-") \(host.stage) \(guest.stage)")
    #expect(guest.board.need?.winner?.winner == "B")
  }

  /// versions.json's `bestOf` switch off (the web's docs/VERSIONS.md): the host's lobby
  /// has no Games row, and a best of kept from an earlier pitch is not put on the new one.
  @Test func withBestOfOffTheLobbyOffersOneGame() async throws {
    let fake = FakePitch()
    let defaults = UserDefaults(suiteName: "best-of-\(UUID().uuidString)")!
    OnlinePitch.keep("games", "5", in: defaults)
    let host = try OnlinePitch(
      url: URL(string: "ws://127.0.0.1:1")!, link: try #require(PitchLink(fake.code)), create: true,
      name: "Plucky Pine", appVersion: "0.0-test", store: TestID("Host_Member"), timing: quick(),
      defaults: defaults, factory: fake.factory)
    host.bestOf = false
    defer { host.close() }
    host.connect()
    try await soon { host.stage == .lobby && host.isHost && !host.optionRows.isEmpty }
    try await Task.sleep(for: .milliseconds(30))
    #expect(!host.optionRows.map(\.id).contains("games"))
    #expect(host.optionRows.first?.id == "scene")
    #expect((host.options["games"] ?? "1") == "1")
  }

  @Test func aBestOfThreeIsPlayedAndPlayAgainStartsTheNextAtOnce() async throws {
    let fake = FakePitch()
    let host = try phone(fake, "Host_Member", "Plucky Pine", create: true)
    defer { host.close() }
    host.connect()
    try await soon { host.stage == .lobby && host.isHost }
    // the lobby's card has the Games row, first after the Scene
    #expect(host.optionRows.map(\.id).prefix(2) == ["scene", "games"])
    try await host.team("A")
    let guest = try phone(fake, "Guest_Member", "Mighty Maple", create: false)
    defer { guest.close() }
    guest.connect()
    try await soon { guest.stage == .lobby }
    try await guest.team("B")
    try await host.option("games", "3")
    // the throw to go off, so the opening alternates and the lobby names who opens
    try await host.option("togo", "off")
    try await soon { host.canStart && guest.options["games"] == "3" && guest.options["togo"] == "off" }
    #expect(host.lobbySeries == nil)

    // game 1: the host resigns, Mighty Maple leads; NEXT GAME on both cards
    #expect(try await host.start(seed: 11, at: at))
    try await soon { guest.stage == .match }
    try await hostResigns(host, guest)
    #expect(guest.winnerSeries?.line == "Game 1 of 3. Mighty Maple leads 1–0")
    #expect(guest.winnerSeries?.next == true)
    #expect(host.winnerSeries?.line == "Game 1 of 3. Mighty Maple leads 1–0")

    // the guest's LOBBY: back without starting; the lobby says the standing and who opens
    // game 2 (Team B, the even games)
    try await guest.playAgain(false)
    try await soon { host.stage == .lobby && guest.stage == .lobby }
    try await Task.sleep(for: .milliseconds(30))
    #expect(host.stage == .lobby)
    #expect(guest.lobbySeries == "Best of 3: game 2 is next, Mighty Maple leads 1–0. Mighty Maple throws first.")
    #expect(host.series()?.first == "B")

    // game 2 from the host's START: Mighty Maple wins the series
    #expect(try await host.start(seed: 12, at: at))
    try await soon { guest.stage == .match }
    try await hostResigns(host, guest)
    #expect(guest.winnerSeries?.line == "Mighty Maple wins the series 2–0")
    #expect(guest.winnerSeries?.next == false)

    // the guest's PLAY AGAIN: the host's phone starts a new series at once
    let before = try #require(host.controller.matchNumber)
    try await guest.playAgain(true)
    try await soon { (guest.controller.matchNumber ?? 0) > before && guest.stage == .match && host.stage == .match }
    let fresh = try #require(host.series())
    #expect(fresh.played == 0 && fresh.game == 1 && fresh.wins == ["A": 0, "B": 0])
  }

  /// On a pitch of one game at a time there is no series, and a guest's PLAY AGAIN still
  /// starts the next match on the host's phone.
  @Test func oneGameAtATimeHasNoSeries() async throws {
    let fake = FakePitch()
    let host = try phone(fake, "Host_Member", "Plucky Pine", create: true)
    defer { host.close() }
    host.connect()
    try await soon { host.stage == .lobby && host.isHost }
    try await host.team("A")
    let guest = try phone(fake, "Guest_Member", "Mighty Maple", create: false)
    defer { guest.close() }
    guest.connect()
    try await soon { guest.stage == .lobby }
    try await guest.team("B")
    try await host.option("togo", "off")
    try await soon { host.canStart && guest.options["togo"] == "off" }
    #expect(try await host.start(seed: 21, at: at))
    try await soon { guest.stage == .match }
    try await hostResigns(host, guest)
    #expect(guest.winnerSeries == nil && host.series() == nil)
    let before = try #require(host.controller.matchNumber)
    try await guest.playAgain(true)
    try await soon { (host.controller.matchNumber ?? 0) > before && host.stage == .match && guest.stage == .match }
  }
}
