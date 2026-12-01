#if os(visionOS)
import RealityKit
import Testing
@testable import KubbRenderer

@MainActor struct SpatialSceneTests {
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
