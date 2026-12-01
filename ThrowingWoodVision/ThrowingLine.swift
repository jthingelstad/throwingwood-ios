import ARKit
import KubbRenderer
import QuartzCore
import RealityKit
import SwiftUI

/// Place the pitch once at the chosen stance. The view stays put during flight,
/// across turn changes, and while the player moves their head.
struct ThrowingLine: View {
  let tracked: TrackedThrow
  @State private var board = SpatialPitch()

  var body: some View {
    RealityView { content in
      content.add(board.root)
      board.root.isEnabled = false
    }
    .task {
      guard let game = tracked.pitch else { return }
      let world = WorldTrackingProvider()
      let session = ARKitSession()
      defer {
        tracked.session = nil
        tracked.world = nil
        session.stop()
        tracked.closeLine()
      }
      do {
        try await session.run([world])
        tracked.session = session
        tracked.world = world
        while !Task.isCancelled {
          if let head = world.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()) {
            let m = head.originFromAnchorTransform
            let back = m.columns.2
            let yaw = atan2(back.x, back.z) + (game.scene.neighboursTurned ? Float.pi : 0)
            let rotation = simd_quatf(angle: yaw, axis: [0, 1, 0])
            let offset = rotation.act(game.spatialStance)
            board.root.orientation = rotation
            board.root.position = [m.columns.3.x-offset.x, 0, m.columns.3.z-offset.z]
            try board.update(game.scene)
            board.root.isEnabled = true
            tracked.lineBoard = board
            tracked.isOpen = true
            break
          }
          try await Task.sleep(for: .milliseconds(20))
        }
        while !Task.isCancelled {
          tracked.cancelStaleSample(at: CACurrentMediaTime())
          try await Task.sleep(for: .milliseconds(60))
        }
      } catch is CancellationError {
      } catch { tracked.prompt = "The throwing line is unavailable. Return to the tabletop." }
    }
    .task(id: tracked.wantsHands) {
      if tracked.wantsHands {
        await tracked.run()
      } else if let world = tracked.world, let session = tracked.session {
        // Disabling tracking releases its provider while keeping the same world origin.
        try? await session.run([world])
      }
    }
  }
}
