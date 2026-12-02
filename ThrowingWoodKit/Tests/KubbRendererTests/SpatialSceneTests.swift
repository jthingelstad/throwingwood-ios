#if os(visionOS)
import Foundation
import RealityKit
import Testing
@testable import KubbRenderer

@MainActor struct SpatialSceneTests {
  @Test func replayHoldsTheFrameAndBothViewpointsUseTheSameWood() throws {
    let folder = try #require(Bundle.module.url(forResource: "build-294", withExtension: nil, subdirectory: "Fixtures/solo"))
    let save = MatchSave(file: folder.appending(path: "solo-match.json"))
    let trail = try #require(save.readTrail()?.trail)
    let entry = try #require(trail.entries.first)
    let shot = try SpatialShotReplay(snapshot: trail.start, action: entry.action.text, appVersion: "test")
    #expect(shot.endHash == entry.hash)

    let feet = SIMD3<Float>(1, 0, 2)
    let facing = simd_quatf(angle: 0.3, axis: [0, 1, 0])
    let line = shot.placement(at: feet, facing: facing)
    let startingPieces = shot.scene.items.map(\.center)
    shot.play()
    shot.advance(0.4) { _ in }
    shot.pause()
    let pausedPieces = shot.scene.items.map(\.center)
    let pausedRotations = shot.scene.items.map { $0.rotation.vector }
    #expect(startingPieces != pausedPieces)
    shot.viewpoint = .target
    let side = shot.placement(at: feet, facing: facing)
    #expect(line.translation != side.translation && side.scale == SIMD3<Float>(repeating: 1))
    // This fixture aims straight from (-2, 0) to (-2, 8) in thrower coordinates.
    let target = SIMD3<Float>(-2, 0, -4)
    let distance = simd_distance(side.rotation.act(target) + side.translation, feet + facing.act([0, 0, -1.65]))
    #expect(distance < 0.001)
    #expect(!shot.advance(60) { _ in Issue.record("Paused playback emitted sound") })
    #expect(shot.time == 0.1 && shot.scene.items.map(\.center) == pausedPieces)
    #expect(shot.scene.items.map { $0.rotation.vector } == pausedRotations)
    shot.play()
    shot.advance(60) { _ in }
    let finalPieces = shot.scene.items.map(\.center)
    #expect(shot.state == .finished && shot.placement(at: feet, facing: facing).matrix == side.matrix)
    shot.viewpoint = .line
    #expect(shot.placement(at: feet, facing: facing).matrix == line.matrix)
    shot.play()
    #expect(shot.time == 0 && shot.scene.items.map(\.center) == startingPieces)
    shot.advance(60) { _ in }
    #expect(shot.state == .finished && shot.scene.items.map(\.center) == finalPieces)
  }

  @Test func campingClearingStaysInPlaceAndLeavesWhenPracticeChanges() throws {
    let session = try PitchSession(appVersion: "test")
    let line = SpatialPitch(fullSize: true), table = SpatialPitch()
    try session.practice(scene: "night")
    var scene = session.scene
    try line.update(scene)
    try table.update(scene)
    let fire = try #require(line.root.findEntity(named: "Campfire"))
    #expect(fire.position(relativeTo: line.root) == SIMD3<Float>(-3.8, 0, 0))
    #expect(line.root.findEntity(named: "Full moon") != nil)
    #expect(table.root.findEntity(named: "Camping clearing") == nil)
    scene.frameSide = "B"
    scene.wideView = false
    try line.update(scene)
    #expect(line.root.findEntity(named: "Campfire") === fire)
    #expect(fire.position(relativeTo: line.root) == SIMD3<Float>(-3.8, 0, 0))
    try session.practice(scene: "day")
    try line.update(session.scene)
    #expect(line.root.findEntity(named: "Camping clearing") == nil)
    #expect(line.root.findEntity(named: "Campfire") == nil)
  }

  @Test func recordedCampingThrowLightsSpatialSparksAndThenClearsThem() throws {
    let game = try PitchSession(appVersion: "test")
    try game.practice(scene: "night")
    game.useLook("night", reduced: false)
    let contact = try #require(game.beginMeterInput())
    try game.applyStroke(.down, offset: .zero, time: 0, contact: contact)
    try game.applyStroke(.move, offset: .init(x: 0, y: 0.22), time: 0.3, contact: contact)
    try game.applyStroke(.move, offset: .init(x: 0, y: -0.08), time: 0.37, contact: contact)
    try game.applyStroke(.up, offset: .init(x: 0, y: -0.09), time: 0.38, contact: contact)

    let sparks = SpatialStardust()
    for _ in 0..<600 {
      try game.tick(1.0 / 60)
      if let dust = game.effects?.dust, let point = dust.live.first {
        sparks.update(dust, turned: false)
        let first = try #require(sparks.root.children.first)
        #expect(first.position == SIMD3<Float>(Float(point.x), Float(point.z), Float(4 - point.y)))
        sparks.update(dust, turned: true)
        #expect(first.position == SIMD3<Float>(Float(-point.x), Float(point.z), Float(point.y - 4)))
        #expect(sparks.root.children.count == min(48, dust.live.count))
        sparks.update(nil, turned: false)
        #expect(sparks.root.children.allSatisfy { !$0.isEnabled })
        return
      }
    }
    Issue.record("The recorded Camping throw produced no visible sparks.")
  }

  @Test func tournamentRendersAnEngineThrowAndEmitsItsSoundAtTheNumberedPitch() throws {
    let game = try PitchSession(appVersion: "test")
    try game.practice(scene: "tournament")
    let board = SpatialPitch(fullSize: true)
    try board.update(game.scene)
    board.tickTournament(session: game, dt: 0)
    let venue = try #require(board.tournament)
    #expect(board.root.findEntity(named: "Pitch sign 1") != nil)
    var sawThrow = false, heardStrike = false
    for _ in 0..<1500 {
      venue.neighbours.drain()
      venue.tick(session: game, dt: 0.08) { source, sound in
        guard sound.kind != .land else { return }
        let pitch = venue.neighbours.field.pitches.first { source.name == "Pitch " + String($0.id + 1) + " sounds" }
        if let pitch {
          let expected = SIMD3<Float>(Float(pitch.offset.x), 0.15, -Float(pitch.offset.y))
          #expect(simd_distance(source.position(relativeTo: board.root), expected) < 0.001)
          #expect(source.components[SpatialAudioComponent.self] != nil)
          #expect(sound.gain > 0 && sound.gain < 0.72)
          heardStrike = true
        }
      }
      for pitch in venue.neighbours.field.pitches {
        guard let (playback, _) = pitch.playing,
              let court = venue.root.findEntity(named: "Pitch " + String(pitch.id + 1)),
              let projectile = court.findEntity(named: playback.recording.projectile.id),
              projectile.position.y > 0.2 else { continue }
        sawThrow = true
      }
      if sawThrow && heardStrike { break }
    }
    #expect(sawThrow)
    #expect(heardStrike)
    game.reduceMotion = true
    board.tickTournament(session: game, dt: 0.1)
    #expect(!venue.neighbours.running)
    #expect(venue.root.findEntity(named: "Pitch sign 2") != nil)
    try game.practice(scene: "night")
    try board.update(game.scene)
    #expect(board.tournament == nil && venue.root.parent == nil)
    #expect(board.root.findEntity(named: "Pitch 2 sounds") == nil)
  }

  @Test func collisionFixturesKeepTheirWorldPoseAcrossEndsAndLeaveWithTheScene() throws {
    let session = try PitchSession(appVersion: "test")
    let board = SpatialPitch()
    var seen: [String] = []
    for venue in ["court", "mars"] {
      try session.practice(scene: venue)
      let obstacles = try #require(session.scene.terrain?.obstacles)
      #expect(!obstacles.isEmpty)
      for side in ["A", "B"] {
        var scene = session.scene
        scene.frameSide = side
        scene.wideView = false
        try board.update(scene)
        for box in obstacles {
          let entity = try #require(board.root.findEntity(named: box.id) as? ModelEntity)
          let position = SIMD3<Float>(Float(box.x), Float(box.z), Float(4 - box.y))
          let size = SIMD3<Float>(Float(2 * box.hx), Float(2 * box.hz), Float(2 * box.hy))
          #expect(simd_distance(entity.position(relativeTo: board.root), position) < 0.001)
          #expect(simd_distance(entity.visualBounds(relativeTo: entity).extents, size) < 0.001)
        }
      }
      seen += obstacles.map(\.id)
    }
    try session.practice(scene: "day")
    try board.update(session.scene)
    for id in seen { #expect(board.root.findEntity(named: id) == nil) }
  }
}
#endif
