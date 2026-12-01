#if os(visionOS)
import RealityKit
import Testing
@testable import KubbRenderer

@MainActor struct SpatialSceneTests {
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
