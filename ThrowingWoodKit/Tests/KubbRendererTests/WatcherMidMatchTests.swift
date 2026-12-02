import Foundation
import KubbEngine
import Testing

@testable import KubbPitch
@testable import KubbRenderer

@MainActor private final class WatcherID: MemberIDStore {
  var id: String?
  init(_ id: String) { self.id = id }
  func load() -> String? { id }
  func save(_ id: String) { self.id = id }
}

@MainActor private func soon(_ test: () -> Bool) async throws {
  for _ in 0..<5000 {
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

/// Someone arriving at a pitch whose match is under way (a watcher, or a player opening the
/// app again) is given the match from the pitch's log, and the pitch's engine rebuilds it a
/// slice at a time (engine 1.7.0). The app's frames run only while `OnlinePitch.tick` says
/// there is something to do (BoardView pauses its display link otherwise, and nothing is
/// drawn until the match is there), so a rebuild in flight has to keep asking for frames, and
/// its end has to put the match on the screen without waiting for another event from the
/// pitch. Before, the first frame after the log said nothing was happening, the frames
/// stopped, and the rebuild crept on at one slice per 200 ms presence tick: an empty pitch
/// with no controls for a minute and more (QA, 2026-12-02).
@Suite @MainActor struct WatcherMidMatchTests {
  @Test func aWatcherArrivingMidMatchIsShownItOnFramesItAsksFor() async throws {
    let fake = FakePitch()
    let host = try PitchController(
      pitch: PitchClient(
        url: URL(string: "ws://127.0.0.1:1")!, pitch: fake.code, appVersion: "0.0-test",
        store: WatcherID("Host_Member"), timing: quick(), factory: fake.factory),
      engines: EngineShelf(appVersion: "0.0-test"))
    host.connect()
    try await host.pitch.ready()
    defer { host.close() }
    #expect(try await host.prepareLobby(options: [:]))
    try await host.joinTeam("A")
    _ = try await host.reduce(
      "setOptions", fields: [("options", .object([("raising", .string("auto")), ("togo", .string("off"))]))])
    let start = JSONText(#"{"year":2026,"month":12,"day":2,"hour":3,"min":0,"utcOffset":-360}"#)
    #expect(try await host.start(seed: 1001, at: start))
    try await soon { host.state == .match }
    var made = 0
    for _ in 0..<40 where made < 6 {
      guard let action = try honestThrow(host) else { break }
      let cpu = try JSONNode.parse(host.need)["cpu"]?.bool == true
      #expect(try await host.take(action, computer: cpu))
      try await soon { host.outstanding.isEmpty }
      made = host.sequence
    }
    try #require(made >= 6)

    let watcher = try OnlinePitch(
      url: URL(string: "ws://127.0.0.1:1")!, link: try #require(PitchLink(fake.code)).observing(true), create: false,
      name: "Brave Birch", appVersion: "0.0-test", store: WatcherID("Phone_Member"),
      observerStore: WatcherID("Watch_Member"), timing: quick(),
      defaults: UserDefaults(suiteName: "watcher-\(UUID().uuidString)")!, factory: fake.factory)
    defer { watcher.close() }
    // a frame each time the screen is told something changed (SwiftUI's update wakes the
    // board), and then on only while the last frame asked for the next
    var woken = false
    var shown = false
    watcher.changed = {
      woken = true
      if watcher.stage == .match && watcher.controller.state == .match && watcher.board.need != nil { shown = true }
    }
    watcher.connect()
    try await soon { watcher.controller.inFlight || watcher.controller.state == .match }
    var frames = 0
    var wantsFrame = true
    for _ in 0..<20_000 {
      if watcher.stage == .match && watcher.controller.state == .match && watcher.board.need != nil { break }
      if woken || wantsFrame {
        woken = false
        wantsFrame = try watcher.tick(1.0 / 60)
        frames += 1
      } else {
        break  // the board's display link would be paused now, with nothing on the screen
      }
      await Task.yield()
    }
    #expect(watcher.stage == .match, "frames: \(frames)")
    #expect(watcher.controller.state == .match, "the rebuild finished (frames: \(frames))")
    #expect(watcher.board.need != nil, "the match is on the board (frames: \(frames))")
    #expect(shown, "the screen was told the match is there")
    #expect(watcher.controller.sequence == made)
    #expect(try watcher.controller.engine.hash() == host.engine.hash())
  }
}
