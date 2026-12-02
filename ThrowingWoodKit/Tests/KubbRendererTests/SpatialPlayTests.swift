import Foundation
import KubbEngine
import Testing
import simd

@testable import KubbRenderer

/// The visionOS app's plain-simd layer (SpatialPlay.swift): a hand's stroke as the engine's
/// Direct delivery, the pinch-and-hold charge, the life-size pitch's anchor, and what a
/// session gives the spatial frame, played through the real engine.
@MainActor struct SpatialPlayTests {
  // MARK: - A synthetic stroke

  /// A hand's offsets sampled at 90 Hz: back along +z to `draw` m over `back` s (rising a
  /// little), a short pause, then forward along -z to `to` m over `forward` s, rising to
  /// `finishY` and drifting `drift` m in x (+ is the thrower's right).
  static func underhand(
    draw: Float = 0.30, back: Double = 0.45, pause: Double = 0.06, to: Float = -0.25,
    forward: Double = 0.18, finishY: Float = 0.2, drift: Float = 0
  ) -> [(offset: SIMD3<Float>, time: Double)] {
    let rate = 90.0
    var out: [(SIMD3<Float>, Double)] = []
    var t = 0.0
    let backCount = Int((back * rate).rounded(.up))
    for i in 1...backCount {
      let f = Double(i) / Double(backCount)
      let ease = Float((1 - cos(.pi * f)) / 2)
      t += 1 / rate
      out.append(([0, 0.04 * Float(f), draw * ease], t))
    }
    for _ in 0..<Int((pause * rate).rounded()) {
      t += 1 / rate
      out.append(([0, 0.04, draw], t))
    }
    let forwardCount = Int((forward * rate).rounded(.up))
    for i in 1...forwardCount {
      let f = Float(i) / Float(forwardCount)
      t += 1 / rate
      out.append(([drift * f, 0.04 + (finishY - 0.04) * f, draw + (to - draw) * f], t))
    }
    return out
  }

  static func swing(
    _ samples: [(offset: SIMD3<Float>, time: Double)], mode: SpatialSwing.Mode = .swing,
    travel: Double = SpatialSwing.lifeTravel
  ) -> SpatialSwing {
    var s = SpatialSwing(mode: mode, travel: travel)
    s.start(at: 0)
    for (offset, time) in samples { s.record(offset, at: time) }
    return s
  }

  // MARK: - SpatialSwing

  @Test func anUnderhandSwingIsADeliveryWithItsDraw() throws {
    let s = Self.swing(Self.underhand())
    #expect(s.active && s.armed)
    let d = try #require(s.delivery())
    // DirectStroke's draw: the farthest point back over the travel (mm over mm)
    #expect(abs(d.draw - 0.30 / 0.45) < 0.01)
    #expect(abs(s.draw - 0.30 / 0.45) < 0.01)
    #expect(d.speed > 1.65 && d.speed <= 8)
    #expect(d.course == 0)
    // the hand rose 0.2 m at the finish: a high finish, clamped to 1
    #expect(d.finish > 0 && d.finish <= 1)
    #expect(!d.forward.isEmpty)
  }

  @Test func aSlowReturnOrNoDrawIsNoThrow() {
    #expect(Self.swing(Self.underhand(forward: 2.0)).delivery() == nil)
    // no draw: the hand only pushes forward
    #expect(Self.swing(Self.underhand(draw: 0, back: 0.1)).delivery() == nil)
    // a draw under the arming distance (0.12 of the travel) is no throw either
    #expect(Self.swing(Self.underhand(draw: 0.03)).delivery() == nil)
    // never started, or cancelled
    #expect(SpatialSwing(mode: .swing, travel: SpatialSwing.lifeTravel).delivery() == nil)
    var cancelled = Self.swing(Self.underhand())
    cancelled.cancel()
    #expect(cancelled.delivery() == nil && !cancelled.active)
  }

  @Test func aStrokeDriftingRightSteersRight() throws {
    // DirectStroke.heading: course = atan2(mid.x - rear.x, rear.y - mid.y) past a 7 degree
    // dead band, times 0.45; a sample's x is the offset's x in mm, so + is the right
    let right = try #require(Self.swing(Self.underhand(drift: 0.15)).delivery())
    let left = try #require(Self.swing(Self.underhand(drift: -0.15)).delivery())
    let straight = try #require(Self.swing(Self.underhand()).delivery())
    #expect(right.course > 0 && right.course <= 10)
    #expect(left.course < 0 && left.course >= -10)
    #expect(abs(right.course + left.course) < 1e-9)
    #expect(straight.course == 0)
    // DirectStroke.rotate turns a straight-ahead target (+y down the pitch) to +x, Team A's
    // right, for a positive course
    #expect(DirectStroke.rotate(x: 0, y: 8, course: right.course).x > 0)
  }

  @Test func aLongerTravelMakesTheSameDrawASmallerFraction() throws {
    let stroke = Self.underhand()
    let life = Self.swing(stroke)
    let long = Self.swing(stroke, travel: 2 * SpatialSwing.lifeTravel)
    #expect(long.draw < life.draw)
    #expect(abs(long.draw - life.draw / 2) < 1e-9)
    let a = try #require(life.delivery()), b = try #require(long.delivery())
    #expect(b.draw < a.draw)
  }

  @Test func aPointerDragDownThenUpPullsLikeAHandBackThenForward() throws {
    var dragDown: [(offset: SIMD3<Float>, time: Double)] = []
    var pullBack: [(offset: SIMD3<Float>, time: Double)] = []
    var t = 0.0
    func add(_ v: Float) {
      t += 1.0 / 90
      dragDown.append(([0, -v, 0], t))
      pullBack.append(([0, 0, v], t))
    }
    for i in 1...27 { add(0.06 * Float(i) / 27) }
    for _ in 0..<5 { add(0.06) }
    for i in 1...9 { add(0.06 - 0.11 * Float(i) / 9) }
    let a = Self.swing(dragDown, mode: .pull, travel: SpatialSwing.tableTravel)
    let b = Self.swing(pullBack, mode: .pull, travel: SpatialSwing.tableTravel)
    let down = try #require(a.delivery())
    let pull = try #require(b.delivery())
    #expect(down == pull)
    #expect(abs(down.draw - 0.06 / SpatialSwing.tableTravel) < 0.01)
    // a swing counts only the horizontal: the same drag down is no draw there
    #expect(Self.swing(dragDown, mode: .swing, travel: SpatialSwing.tableTravel).delivery() == nil)
  }

  // MARK: - SpatialCharge

  @Test func theChargeRisesSteadilyAndClamps() {
    var previous = -1.0
    for i in 0...40 {
      let t = Double(i) * 0.05
      let d = SpatialCharge.draw(after: t)
      #expect(d >= previous)
      #expect(d >= 0 && d <= SpatialCharge.fullDraw)
      previous = d
      if t <= SpatialCharge.fullSeconds {
        #expect(abs(SpatialCharge.seconds(for: d) - t) < 1e-9)
      }
    }
    #expect(SpatialCharge.draw(after: SpatialCharge.fullSeconds) == SpatialCharge.fullDraw)
    #expect(SpatialCharge.draw(after: 10) == SpatialCharge.fullDraw)
    #expect(SpatialCharge.draw(after: -1) == 0)
    #expect(abs(SpatialCharge.seconds(for: SpatialCharge.fullDraw) - SpatialCharge.fullSeconds) < 1e-12)
  }

  @Test func aChargeTooShortIsNoThrow() throws {
    #expect(SpatialCharge.delivery(draw: 0) == nil)
    #expect(SpatialCharge.delivery(draw: 0.119) == nil)
    let low = try #require(SpatialCharge.delivery(draw: 0.12))
    #expect(low.draw == 0.12 && low.course == 0 && low.finish == 0)
    let full = try #require(SpatialCharge.delivery(draw: 3))
    #expect(full.draw == SpatialCharge.fullDraw)
    // the same charge is the same delivery
    #expect(SpatialCharge.delivery(draw: 0.8) == SpatialCharge.delivery(draw: 0.8))
  }

  // MARK: - PitchAnchor

  /// Only the Tournament's grass is mown in stripes, three 1 m bands along the pitch as the
  /// phone draws them; Park and every other scene are plain (QA 2026-12-02: Park had
  /// crosswise stripes).
  @Test func onlyTheTournamentIsMownInStripes() {
    let across = stride(from: -2.45, through: 2.45, by: 0.1).map { $0 }
    for look in ["day", "beach", "night", "court", "snow", "bw", "neon", "mars"] {
      let surface = SceneID.entry(look).surface
      #expect(!across.contains { SpatialPalette.mown(look: look, surface: surface, x: $0) }, "\(look)")
    }
    let mown = across.filter { SpatialPalette.mown(look: "tournament", surface: .grass, x: $0) }
    #expect(mown.count == 30)
    #expect(SpatialPalette.mown(look: "tournament", surface: .grass, x: -2.45))
    #expect(!SpatialPalette.mown(look: "tournament", surface: .grass, x: -1.45))
    #expect(SpatialPalette.mown(look: "tournament", surface: .grass, x: 0))
    #expect(SpatialPalette.mown(look: "tournament", surface: .grass, x: 2.45))
    #expect(!SpatialPalette.mown(look: "tournament", surface: .sand, x: 0))
  }

  /// The drawn king is the engine's height: its crown is cut into the top of the 30 cm box,
  /// not stood on it (QA 2026-12-02: the teeth stood 3 cm above, a 33 cm king).
  @Test func theKingsCrownIsInsideItsHeight() throws {
    let king = try PieceSpecs.load().king
    let height = Float(2 * king.hz), width = Float(2 * king.hx)
    typealias Crown = SpatialPalette.Crown
    // the teeth's tops a hair over the box's top (never in its plane), the king 30 cm to
    // the millimetre; their feet inside the box
    let top = Crown.toothY(height: height) + Crown.toothHeight / 2
    #expect(top > height / 2 && top - height / 2 < 0.001)
    #expect(Crown.toothY(height: height) - Crown.toothHeight / 2 > 0)
    // proud of the faces by under a millimetre, never in their plane
    let outer = Crown.toothX(width: width) + Crown.tooth / 2
    #expect(outer > width / 2 && outer - width / 2 < 0.001)
  }

  /// The headset's set names are the engine's own words (QA 2026-12-02: Inspect a set said
  /// "Usa set" and "Nasa set").
  @Test func setNamesAreTheEnginesWords() throws {
    let engine = try Engine(appVersion: "test")
    struct Catalogue: Decodable { struct Set: Decodable { let id, name: String }; let sets: [Set] }
    let sets = try JSONDecoder().decode(Catalogue.self, from: Data(engine.call("scenes").utf8)).sets
    #expect(!sets.isEmpty)
    for s in sets { #expect(SpatialPalette.setName(s.id) == s.name, "\(s.id)") }
  }

  @Test func theYawTurnsThePitchToTheWayAPersonFaces() {
    #expect(PitchAnchor.yaw(facing: [0, 0, -1]) == 0)
    #expect(abs(PitchAnchor.yaw(facing: [-1, 0, 0]) - .pi / 2) < 1e-6)
    #expect(abs(PitchAnchor.yaw(facing: [1, 0, 0]) + .pi / 2) < 1e-6)
    // looking straight down (or nearly) keeps -z
    #expect(PitchAnchor.yaw(facing: [0, -1, 0]) == 0)
    #expect(PitchAnchor.yaw(facing: [0.01, -1, 0.02]) == 0)
    // the pitch's -z, turned by the yaw, is the way the head looks (flattened)
    for facing: SIMD3<Float> in [[0.3, -0.4, -0.8], [-0.9, 0.1, 0.2], [0.5, -0.7, 0.5]] {
      let anchor = PitchAnchor(yaw: PitchAnchor.yaw(facing: facing), translation: .zero)
      let throwing = anchor.rotation.act([0, 0, -1])
      let flat = simd_normalize(SIMD3<Float>(facing.x, 0, facing.z))
      #expect(simd_distance(throwing, flat) < 1e-5)
    }
  }

  @Test func placingPutsTheSpotBehindTheStanceAtTheFeet() {
    let stance = SIMD3<Float>(0.4, 0.03, 4.0)
    let feet = SIMD3<Float>(1.2, 0, -0.7)
    for yaw: Float in [-.pi, -1.1, 0, 0.3, .pi / 2, 2.5] {
      for behind: Float in [0, 0.15, 0.4] {
        let anchor = PitchAnchor.placing(stance, at: feet, yaw: yaw, behind: behind)
        #expect(anchor.yaw == yaw)
        #expect(anchor.translation.y == 0)
        let spot = anchor.room(stance + [0, 0, behind])
        #expect(abs(spot.x - feet.x) < 1e-5 && abs(spot.z - feet.z) < 1e-5)
        #expect(abs(spot.y - stance.y) < 1e-6)
        for p: SIMD3<Float> in [[0, 0, 0], [-2, 0.1, -4], [1.5, 0.3, 3.2]] {
          #expect(simd_distance(anchor.pitch(anchor.room(p)), p) < 1e-5)
        }
      }
      let anchor = PitchAnchor.placing(stance, at: feet, yaw: yaw)
      #expect(!anchor.needsMoving(stance: stance, feet: feet))
      #expect(anchor.needsMoving(stance: stance, feet: feet + [2, 0, 0]))
      #expect(anchor.needsMoving(stance: stance, feet: feet + [0, 0, -2]))
      // a step within the tolerance is not a move
      #expect(!anchor.needsMoving(stance: stance, feet: feet + [0.3, 0, 0]))
    }
  }

  // MARK: - Through the engine

  struct Thrown {
    let result: ThrowResult
    /// Every piece where the throw's recording leaves it (the engine's own poses).
    let final: [SpatialPiece]
    /// The thrown piece's path, and where it came to rest; the marker before the throw.
    let path: [SIMD3<Float>]
    let rest: SIMD3<Float>?
    let marker: SIMD3<Float>
  }

  /// One throw from the aim: a Direct delivery on a fresh meter contact, then the session
  /// ticked until the throw has played out and the next aim is ready.
  static func throwOnce(_ s: PitchSession, _ delivery: DirectStroke.Delivery) throws -> Thrown {
    #expect(s.canAim)
    let marker = try #require(s.spatialMarker)
    let id = try #require(s.beginMeterInput())
    #expect(try s.applyDirectStroke(delivery, contact: id))
    var track: SpatialTrack?
    var result: ThrowResult?
    for _ in 0..<6000 {
      try s.tick(1.0 / 60)
      if track == nil, s.hasPlayback { track = s.spatialTrack() }
      if let r = s.result { result = r }
      if result != nil, !s.playing, s.canAim { break }
    }
    #expect(!s.playing && s.canAim)
    let shown = try #require(result)
    let t = try #require(track)
    let final = t.pieces(at: t.duration)
    let rest = t.projectileIds.first.flatMap { id in final.first { $0.id == id }?.position }
    return Thrown(result: shown, final: final, path: t.path(), rest: rest, marker: marker)
  }

  @Test func aPracticeAimsInTheSpatialFrame() throws {
    let s = try PitchSession(appVersion: "test")
    try s.practice(scene: "day")
    #expect(s.canAim)
    let stance = try #require(s.spatialStanceSpot)
    let marker = try #require(s.spatialMarker)
    // Team A throws from its baseline (z = +4) toward -z
    #expect(abs(stance.z - 4) < 0.5)
    #expect(marker.z < 0)
    let pieces = s.spatialPieces
    #expect(pieces.contains { $0.kind == "kubb" })
    #expect(pieces.filter { $0.kind == "king" }.count == 1)
    for p in pieces { #expect(p.position.y >= 0, "\(p.id) at \(p.position)") }
    #expect(s.spatialPlannedDraw > 0.12 && s.spatialPlannedDraw <= SpatialCharge.fullDraw)

    // a look and a pinch at a far-baseline kubb away from the marker moves the aim to it
    let far = pieces.filter { $0.kind == "kubb" && $0.position.z < -3 }
    let kubb = try #require(far.max { abs($0.position.x - marker.x) < abs($1.position.x - marker.x) })
    #expect(abs(kubb.position.x - marker.x) > 0.3)
    try s.aimSpatially(kubb.position)
    let moved = try #require(s.spatialMarker)
    let gap = simd_distance(SIMD2(moved.x, moved.z), SIMD2(kubb.position.x, kubb.position.z))
    #expect(gap < 0.2, "marker \(moved) for kubb \(kubb.position)")
  }

  @Test func aChargeAtThePlannedDrawThrowsAndLands() throws {
    let s = try PitchSession(appVersion: "test")
    try s.practice(scene: "day")
    let draw = s.spatialPlannedDraw
    let thrown = try Self.throwOnce(s, try #require(SpatialCharge.delivery(draw: draw)))
    let rest = try #require(thrown.rest)
    let miss = simd_distance(SIMD2(rest.x, rest.z), SIMD2(thrown.marker.x, thrown.marker.z))
    print(
      "SpatialPlayTests charge: planned draw \(draw), flag \(thrown.result.headline ?? "-"),"
        + " words \(thrown.result.words.map(\.text)), baton at \(rest), marker \(thrown.marker),"
        + " \(miss) m from it")
    // a charge held to the planned draw is the planned throw: full power (never a slow
    // flick, which a person holding a pinch could do nothing about) and at the target
    let words = thrown.result.words.map(\.text)
    #expect(words.contains("POWER ON"), "\(words)")
    #expect(!words.contains("SLOW"))
    #expect(miss < 0.5)
  }

  /// Vision Pro's VoiceOver throw (QA visionos 1): the hold let go on the mark, the planned
  /// draw, as one action: the same delivery as that hold, a throw that lands at the target,
  /// and nothing to throw while the session cannot aim.
  @Test func theVoiceOverThrowIsTheHoldLetGoOnTheMark() throws {
    let s = try PitchSession(appVersion: "test")
    try s.practice(scene: "day")
    let planned = try #require(SpatialCharge.planned(s))
    #expect(planned == SpatialCharge.delivery(draw: SpatialCharge.draw(after: SpatialCharge.seconds(for: s.spatialPlannedDraw))))
    let thrown = try Self.throwOnce(s, planned)
    let rest = try #require(thrown.rest)
    #expect(simd_distance(SIMD2(rest.x, rest.z), SIMD2(thrown.marker.x, thrown.marker.z)) < 0.5)
    #expect(!thrown.result.words.map(\.text).contains("SLOW"))
    // a throw in the air: nothing to throw again until it has landed
    let busy = try PitchSession(appVersion: "test")
    try busy.practice(scene: "day")
    let id = try #require(busy.beginMeterInput())
    #expect(try busy.applyDirectStroke(planned, contact: id))
    #expect(!busy.canAim && SpatialCharge.planned(busy) == nil)
  }

  /// What Vision Pro says when its swing cannot see the hands (QA visionos 9, M4): nothing
  /// while asking or tracking; otherwise a coach line and board lines that name hand
  /// tracking and Throw by holding, Settings where allowing it helps, and the pinch, pull
  /// and push only where no hand tracking runs (it is the fallback then).
  @Test func theSwingSaysWhenItCannotSeeTheHands() throws {
    for state in [HandAccess.asking, .tracking] {
      #expect(!state.swingOff && state.coachLine == nil && state.boardLines == nil)
    }
    for state in [HandAccess.denied, .unsupported, .failed, .lost, .unseen] {
      #expect(state.swingOff)
      let coach = try #require(state.coachLine)
      let board = try #require(state.boardLines).joined(separator: " ")
      #expect(coach.contains("Throw by holding"), "\(state)")
      #expect(board.contains("hand tracking") && board.contains("Throw by holding works without hand tracking"), "\(state)")
      #expect(board.contains("Settings, Apps, Throwing Wood") == (state == .denied), "\(state)")
      #expect(coach.contains("Settings, Apps, Throwing Wood") == (state == .denied), "\(state)")
      #expect(board.contains("pull it back and push it forward") == (state != .unseen), "\(state)")
      #expect(!coach.lowercased().contains("swing underhand"))
    }
    #expect(HandAccess.holdButton == "Turn on Throw by holding")
  }

  @Test func aSwungDeliveryThrowsAndLands() throws {
    let s = try PitchSession(appVersion: "test")
    try s.practice(scene: "day")
    let delivery = try #require(Self.swing(Self.underhand()).delivery())
    let thrown = try Self.throwOnce(s, delivery)
    let rest = try #require(thrown.rest)
    print(
      "SpatialPlayTests swing: draw \(delivery.draw) (planned \(s.spatialPlannedDraw)),"
        + " speed \(delivery.speed), flag \(thrown.result.headline ?? "-"),"
        + " words \(thrown.result.words.map(\.text)), baton at \(rest), marker \(thrown.marker)")
    #expect(rest.z < 4)
  }

  @Test func aNaturalUnderhandAtThePlannedDrawIsOnTarget() throws {
    let s = try PitchSession(appVersion: "test")
    try s.practice(scene: "day")
    let back = Float(s.spatialPlannedDraw * SpatialSwing.lifeTravel)
    // the release a hand's width above the pick-up: the neutral finish
    let swing = Self.swing(Self.underhand(draw: back, finishY: Float(SpatialSwing.neutralRise)))
    #expect(swing.finishTrim == 0)
    let thrown = try Self.throwOnce(s, try #require(swing.delivery()))
    let rest = try #require(thrown.rest)
    let miss = simd_distance(SIMD2(rest.x, rest.z), SIMD2(thrown.marker.x, thrown.marker.z))
    let words = thrown.result.words.map(\.text)
    #expect(words.contains("POWER ON"), "\(words)")
    #expect(miss < 0.6, "\(words) \(miss) m")
  }

  @Test func theSameChargeFromAFreshPracticeIsTheSameThrow() throws {
    // practice has no seed of its own (the engine's ground seed is 0 for a practice), so a
    // fresh practice in the same scene is the same start, and the same charge the same
    // throw. A practice has no snapshot, so no hash ("only a match has a snapshot"): the
    // throws are compared pose for pose, the engine's own numbers.
    var starts: [[SpatialPiece]] = []
    var played: [Thrown] = []
    for _ in 0..<2 {
      let s = try PitchSession(appVersion: "test")
      try s.practice(scene: "day")
      starts.append(s.spatialPieces)
      let delivery = try #require(SpatialCharge.delivery(draw: s.spatialPlannedDraw))
      played.append(try Self.throwOnce(s, delivery))
    }
    #expect(starts[0] == starts[1])
    #expect(played[0].result == played[1].result)
    #expect(played[0].final.map(\.engine) == played[1].final.map(\.engine))
    #expect(played[0].path == played[1].path)
    #expect(played[0].final.map(\.engine) != starts[0].map(\.engine))
  }
}
