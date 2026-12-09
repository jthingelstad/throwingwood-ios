import CoreGraphics
import Foundation
import KubbEngine
import KubbPitch
import Testing

@testable import KubbRenderer

/// Kid matches (engine 0.15, kubb-engine docs/notes/kid-mode.md): the Kid computer makes
/// the match a Kid match; since engine 2.1 it is its own game, KID MODE (`new { mode =
/// "kid" }`, `startSolo(kid: true)`), never a level. The app draws the Kid line, words
/// STAND for it and says "Kid match", and never tells a child they were punished or lost.
@MainActor struct KidTests {
  static func kidMatch(scene: String = "day") throws -> PitchSession {
    let app = try PitchSession(appVersion: "test")
    let chosen = app.options.choosing(scene: scene, app.options.defaults)
    try app.startSolo(name: "Mighty Maple", selections: chosen, save: nil, kid: true)
    return app
  }

  /// Engine 2.1: the Computer row is Beginner, Club and Pro; Kid is KID MODE on home.
  @Test func kidIsOffTheComputerRow() throws {
    let app = try PitchSession(appVersion: "test")
    let row = try #require(app.options.cardRows(app.options.defaults).first { $0.id == "computer" })
    #expect(row.choices.map { $0[0] } == ["beginner", "club", "pro"])
    #expect(!app.options.levels.contains("kid"))
  }

  /// Kid mode's door: a Kid match whatever the card's computer and throw to go say, and
  /// its kept snapshot says it is one (KID MODE resumes only it, PLAY THE COMPUTER never).
  @Test func kidModesDoorMakesAKidMatch() throws {
    let app = try PitchSession(appVersion: "test")
    var chosen = app.options.defaults
    chosen["computer"] = "pro"
    chosen["togo"] = "on"
    try app.startSolo(name: "Mighty Maple", selections: chosen, save: nil, kid: true)
    #expect(app.need?.kid == true && app.need?.kind == "throw")
    #expect(PitchSession.isKidMatch(try app.engine.call("snapshot")))
    try app.startSolo(name: "Mighty Maple", selections: chosen, save: nil)
    #expect(app.need?.kid != true)
    #expect(!PitchSession.isKidMatch(try app.engine.call("snapshot")))
    #expect(!PitchSession.isKidMatch("not json"))
  }

  /// The Kid computer makes a Kid match: three base kubbs a side, the Kid line in the aim
  /// and on the scene, STAND worded for it, the hand-off's kicker.
  @Test func aKidMatch() throws {
    let app = try Self.kidMatch()
    #expect(app.need?.kid == true)
    let base = app.scene.items.filter { $0.kind == "kubb" }
    #expect(base.filter { $0.team == "A" }.count == 3 && base.filter { $0.team == "B" }.count == 3)
    let kid = try #require(app.scene.kidY)
    #expect(abs(kid - 2) < 0.001)
    #expect(app.standAim.kidY == kid)
    #expect(HandoffWords.kid(app.need) == "Kid match · throw from the cones")
    // the stance starts on the Kid line, and STAND says so
    let p = app.standPoint
    #expect(StandPad.caption(x: p.x, y: p.y, aim: app.standAim) == "MIDDLE, ON THE KID LINE. STAND ANYWHERE FROM BEHIND YOUR LINE UP TO THE KID LINE.")
    #expect(StandPad.valueText(x: p.x, y: p.y, aim: app.standAim) == "middle, on the kid line")
    // VoiceOver's minimap names it
    #expect(app.kidLineOut == 2)
    #expect(MeterWords.mapSummary(standing: ["A": 3, "B": 3], teams: nil, metres: 6, kidLine: app.kidLineOut)
      == "Map of the pitch: Team A 3 kubbs standing, Team B 3. The target is 6 metres out. The Kid line is 2 metres out.")
    // a kubb's limit is the Kid line too
    let kubb = StandAim(projectile: "kubb", lineY: 0, forwardY: 2, kidY: 2)
    #expect(StandPad.Span(kubb).limit == 2)
    #expect(StandPad.Span(StandAim(projectile: "kubb", lineY: 0, forwardY: 0)).limit == 0)
    // any other match has none of it
    let club = try PitchSession(appVersion: "test")
    try club.startSolo(name: "Mighty Maple", selections: club.options.defaults, save: nil)
    #expect(club.need?.kid != true && club.scene.kidY == nil && HandoffWords.kid(club.need) == nil)
    #expect(club.scene.items.filter { $0.kind == "kubb" && $0.team == "A" }.count == 5)
  }

  @Test func theKicker() throws {
    func need(_ json: String) throws -> MatchNeed { try JSONDecoder().decode(MatchNeed.self, from: Data(json.utf8)) }
    #expect(HandoffWords.kid(try need(#"{"kind":"throw","kid":true,"setup":{"n":1,"of":6,"projectile":"baton","label":"","kingShot":true}}"#)) == "Kid match · the king from your line")
    #expect(HandoffWords.kid(try need(#"{"kind":"raise","kid":true}"#)) == "Kid match")
    #expect(HandoffWords.kid(try need(#"{"kind":"throw"}"#)) == nil)
    for line in [HandoffWords.kidLines.cones, HandoffWords.kidLines.king, HandoffWords.kidLines.plain] {
      for word in ["punish", "lose", "lost", "out"] { #expect(!line.lowercased().contains(word)) }
    }
  }

  /// The flag a Kid ruling shows (the web's flagFor): the king stood back up and a kubb
  /// placed say so; a helicopter that counts shows what it did, never HELICOPTER.
  @Test(arguments: [
    (#"{"flag":"1 DOWN","ruling":{"short":"KING BACK UP","code":"field","parts":[{"code":"field"},{"code":"kingUp"}]}}"#, "KING BACK UP"),
    (#"{"flag":"MISS","ruling":{"short":"KING BACK UP","code":"kingUp","parts":[{"code":"kingUp"}]}}"#, "KING BACK UP"),
    (#"{"flag":"IN","ruling":{"short":"OUT TWICE: PLACED","code":"placed","parts":[{"code":"placed"}]}}"#, "OUT TWICE: PLACED"),
    (#"{"flag":"HELICOPTER","ruling":{"short":"1 DOWN","code":"field","parts":[{"code":"field"},{"code":"helicopterCounts"}]}}"#, "1 DOWN"),
    (#"{"flag":"2 DOWN","ruling":{"short":"2 DOWN","code":"field","parts":[{"code":"field"},{"code":"helicopterCounts"}]}}"#, "2 DOWN"),
    (#"{"flag":"HELICOPTER","ruling":{"short":"HELICOPTER: DOESN'T COUNT","code":"helicopter"}}"#, "HELICOPTER"),
    (#"{"flag":"2 DOWN"}"#, "2 DOWN"),
  ])
  func kidRulingsFlag(json: String, flag: String) throws {
    let r = try JSONDecoder().decode(ThrowResult.self, from: Data(json.utf8))
    #expect(r.shownFlag == flag)
  }

  /// The Kid line drawn: its cones stand on the pitch's picture in every scene, and the
  /// minimap marks it. SCENE_LOOKS_OUT keeps the pictures.
  @Test(arguments: SceneID.catalogue.map(\.id))
  func theKidLineIsDrawn(scene: String) throws {
    let app = try Self.kidMatch(scene: scene)
    app.dismissHandoff()
    // the thrower stands on the line, so the aim's own view is past it: the side view
    // (ARC open) shows it, its cones and the thrower's spot on it
    try app.togglePlan()
    for _ in 0..<60 { try app.tick(1.0 / 60) }
    let size = SceneLooksTests.upright
    let ctx = SceneLooksTests.draw(app, size)
    SceneLooksTests.keep(ctx, "\(scene)-kid-side")
    var without = app.scene
    without.kidY = nil
    let plain = SceneLooksTests.picture(size) { c in
      PitchRenderer.draw(in: c, size: size, camera: app.shownCamera, scene: without, look: scene)
    }
    #expect(SceneLooksTests.pixels(ctx) != SceneLooksTests.pixels(plain))
    // and the minimap marks it
    func map(_ s: PitchScene) -> [UInt8] {
      SceneLooksTests.pixels(SceneLooksTests.picture(CGSize(width: 90, height: 130)) { c in
        s.drawMap(in: c, rect: CGRect(x: 4, y: 4, width: 80, height: 120), look: scene)
      })
    }
    #expect(map(app.scene) != map(without))
  }
}
