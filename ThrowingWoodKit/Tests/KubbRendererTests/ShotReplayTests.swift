import CoreGraphics
import Foundation
import KubbEngine
import Testing

@testable import KubbRenderer

/// The Apple TV's instant replay (`ShotReplay`, docs/TVOS.md "The match"): which throws
/// are replayed, and a replay is the throw that was shown, frame for frame, slower, with
/// nothing done to the match.
@MainActor struct ShotReplayTests {
  static func result(_ json: String) throws -> ThrowResult {
    try JSONDecoder().decode(ThrowResult.self, from: Data(json.utf8))
  }

  @Test func notableThrowsAreDoublesAndKings() throws {
    #expect(ShotReplay.notable(try Self.result(#"{"flag":"2 DOWN"}"#)))
    #expect(ShotReplay.notable(try Self.result(#"{"flag":"5 DOWN"}"#)))
    #expect(ShotReplay.notable(try Self.result(#"{"flag":"MISS","ruling":{"short":"KING DOWN"}}"#)))
    #expect(ShotReplay.notable(try Self.result(#"{"flag":"1 DOWN","ruling":{"short":"KING TOO EARLY: GAME OVER"}}"#)))
    #expect(!ShotReplay.notable(try Self.result(#"{"flag":"1 DOWN"}"#)))
    #expect(!ShotReplay.notable(try Self.result(#"{"flag":"MISS"}"#)))
    #expect(!ShotReplay.notable(try Self.result(#"{"flag":"HELICOPTER"}"#)))
    // a Kid match's king stood back up is never shown again
    #expect(!ShotReplay.notable(try Self.result(#"{"flag":"MISS","ruling":{"short":"KING BACK UP","code":"kingUp"}}"#)))
    // nor a king shot that missed: the engine's short words for it name the king
    #expect(!ShotReplay.notable(try Self.result(#"{"flag":"MISS","ruling":{"short":"KING STANDS","code":"kingMiss"}}"#)))
    #expect(!ShotReplay.notable(try Self.result(#"{"flag":"MISS","ruling":{"short":"KING STANDS"}}"#)))
    #expect(!ShotReplay.notable(try Self.result(#"{"flag":"1 DOWN","ruling":{"short":"TOO NEAR THE KING"}}"#)))
    // the king's codes alone are enough
    #expect(ShotReplay.notable(try Self.result(#"{"flag":"1 DOWN","ruling":{"code":"kingWin"}}"#)))
    #expect(ShotReplay.notable(try Self.result(#"{"flag":"1 DOWN","ruling":{"parts":[{"code":"kingEarly"}]}}"#)))
    // a king shot's replay says the king fell, not the recording's "1 DOWN"
    #expect(ShotReplay.headline(try Self.result(#"{"flag":"1 DOWN","ruling":{"short":"KING DOWN","code":"kingWin"}}"#)) == "KING DOWN")
    #expect(ShotReplay.headline(try Self.result(#"{"flag":"2 DOWN","ruling":{"short":"2 DOWN"}}"#)) == "2 DOWN")
    // nor a throw to go, whatever it toppled
    #expect(!ShotReplay.notable(try Self.result(#"{"flag":"2 DOWN","togo":true}"#)))
  }

  /// One honest throw at the advantage group, every frame at 60 Hz, sliced as the app
  /// plays it: the recorder keeps every shown frame and the replay walks them again at
  /// `ShotReplay.speed`, ending on the recording's last pose; the match is untouched.
  @Test func replayIsTheShownThrowSlower() throws {
    let app = try PitchSession(appVersion: "test")
    app.slicing = true
    app.sliceBudgetMs = 1
    try app.restore(try SliceTests.groupOfFive(), save: nil)
    app.dismissHandoff()
    #expect(app.canAim)
    let recorder = ShotRecorder()
    let dt = 1.0 / 60
    func frame() throws {
      recorder.before(app)
      try app.tick(dt)
      recorder.after(app, dt: dt)
    }
    for p in try SliceTests.armPoints(app.dial) {
      app.sample(p)
      try frame()
    }
    app.sample(nil)
    var frames = 0
    while (app.playing || recorder.shot == nil) && frames < 4000 {
      try frame()
      frames += 1
    }
    let shot = try #require(recorder.shot)
    #expect(shot.frames.count > 20)
    // the shown times only move on, from the release to the throw's rest
    #expect(zip(shot.frames, shot.frames.dropFirst()).allSatisfy { $0.t <= $1.t })
    #expect(shot.frames.first!.t < 0.2)
    #expect(abs(shot.frames.last!.t - shot.recording.duration) < 0.05)
    let hash = try app.engine.hash()

    let replay = try #require(ShotReplay(shot))
    let shown = shot.frames.reduce(0) { $0 + $1.dt }
    #expect(abs(replay.duration - (shown / ShotReplay.speed + ShotReplay.hold)) < 1e-9)
    var played = 0.0
    while replay.tick(dt) { played += dt }
    #expect(replay.done)
    #expect(abs(played - replay.duration) < 0.05)
    // the last picture is the throw's rest, piece for piece
    let rest = Playback(shot.recording).pieces(at: shot.frames.last!.t)
    #expect(replay.scene.items.map(\.id) == rest.map(\.id))
    for (a, b) in zip(replay.scene.items, rest) { #expect(abs(a.x - b.x) < 1e-9 && abs(a.y - b.y) < 1e-9) }
    // a replay never touches the match
    #expect(try app.engine.hash() == hash)
  }
}
