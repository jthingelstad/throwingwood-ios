import ARKit
import KubbRenderer
import QuartzCore
import RealityKit
import SwiftUI

/// The controls and the piece to pick up share a fixed frame at the player's
/// starting position. Only the held piece moves during the gesture.
struct ThrowingLine<Controls: View>: View {
  let match: VisionMatch
  let mayThrow: Bool
  let target: (SIMD3<Float>) -> Void
  @ViewBuilder let controls: () -> Controls
  @State private var board = SpatialPitch(fullSize: true)
  @State private var player = Entity()
  @State private var grip = ModelEntity()
  @State private var holding = false
  @State private var draw: Float = 0
  @State private var displacement = SIMD3<Float>.zero
  @State private var started = Date.distantPast
  @State private var samples: [VisionMatch.HandSample] = []
  @GestureState private var dragging = false
  @State private var ready = false

  var body: some View {
    RealityView { content, attachments in
      content.add(board.root)
      content.add(player)
      player.addChild(grip)
      board.root.isEnabled = false
      grip.name = "Throwing wood"
      grip.components.set(InputTargetComponent())
      grip.components.set(HoverEffectComponent())
      if let panel = attachments.entity(for: "line-controls") { player.addChild(panel) }
    } update: { _, attachments in
      if let panel = attachments.entity(for: "line-controls") {
        panel.position = [-0.30, -0.23, -0.93]
      }
      grip.isEnabled = ready && mayThrow
      grip.position = SIMD3<Float>(0.15, -0.35, -0.50) + displacement
      let kubb = match.pitch?.projectile == "kubb"
      let piece = kubb ? "kubb" : "baton"
      let appearance = piece + (match.pitch?.scene.look == "night" ? "-night" : "")
      if grip.model == nil || grip.name != appearance {
        grip.name = appearance
        let mesh: MeshResource = kubb ? .generateBox(size: [0.07, 0.15, 0.07], cornerRadius: 0.003)
                                      : .generateCylinder(height: 0.30, radius: 0.022)
        let wood = SpatialPitch.woodMaterial(kind: piece, look: match.pitch?.scene.look)
        grip.model = ModelComponent(mesh: mesh, materials: [wood])
        grip.orientation = simd_quatf(angle: kubb ? 0 : .pi / 3, axis: [0,0,1])
        grip.components.set(CollisionComponent(shapes: [.generateBox(size: [0.10, kubb ? 0.18 : 0.32, 0.10])]))
      }
    } attachments: {
      Attachment(id: "line-controls") {
        controls().padding(16).glassBackgroundEffect()
      }
    }
    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global).targetedToEntity(grip)
      .updating($dragging) { _, active, _ in active = true }.onChanged { drag in
      guard mayThrow else { resetGrip(); return }
      if !holding {
        guard match.beginDraw() else { return }
        started = drag.time
        holding = true
      }
      record(drag)
    }.onEnded { drag in
      guard holding else { return }
      record(drag)
      finishGrip(at: drag.time)
    })
    .simultaneousGesture(SpatialTapGesture().targetedToAnyEntity().onEnded { tap in
      guard tap.entity.name == "Pitch" else { return }
      target(tap.convert(tap.location3D, from: .local, to: board.root))
    })
    .onChange(of: dragging) { if !dragging && holding { resetGrip() } }
    .onChange(of: mayThrow) { if !mayThrow { resetGrip() } }
    .task {
      defer {
        resetGrip()
        board.closeTournament()
        if match.lineBoard === board { match.lineBoard = nil }
      }
      let world = WorldTrackingProvider()
      let session = ARKitSession()
      defer { session.stop() }
      // Keep the return and assisted throw controls usable immediately.
      player.position = [0, 1.45, 0]
      do {
        if WorldTrackingProvider.isSupported {
          try await session.run([world])
          while !Task.isCancelled {
            if let head = world.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()) {
              let m = head.originFromAnchorTransform
              player.position = [m.columns.3.x, m.columns.3.y, m.columns.3.z]
              player.orientation = simd_quatf(angle: atan2(m.columns.2.x, m.columns.2.z), axis: [0,1,0])
              break
            }
            try await Task.sleep(for: .milliseconds(20))
          }
        }
        try Task.checkCancellation()
        guard let game = match.pitch else { return }
        let reverse = simd_quatf(angle: game.scene.neighboursTurned ? .pi : 0, axis: [0,1,0])
        board.root.orientation = player.orientation * reverse
        let stance = board.root.orientation.act(game.spatialStance)
        board.root.position = [player.position.x - stance.x, 0, player.position.z - stance.z]
        try board.update(game.scene, effects: game.effects)
        try await board.prepareSound()
        board.root.isEnabled = true
        match.lineBoard = board
        ready = true
        while !Task.isCancelled { try await Task.sleep(for: .seconds(60)) }
      } catch is CancellationError {
      } catch {
        match.throwHint = "The throwing line could not be placed. Return to tabletop and try again."
      }
    }
  }

  private func record(_ drag: EntityTargetValue<DragGesture.Value>) {
    let from = drag.convert(drag.startLocation3D, from: .global, to: player)
    let to = drag.convert(drag.location3D, from: .global, to: player)
    displacement = to - from
    draw = max(draw, displacement.z)
    let t = drag.time.timeIntervalSince(started)
    if t <= 4 {
      samples.append(.init(offset: CGPoint(x: Double(displacement.x) / 0.45,
                                           y: Double(displacement.z) / 0.45), time: t))
    }
  }

  private func finishGrip(at time: Date) {
    if mayThrow, draw >= 0.02 {
      do {
        if displacement.z < -0.012 && time.timeIntervalSince(started) <= 4 {
          try match.releaseSwing(samples)
        } else {
          try match.release(strength: Double(draw / 0.20))
        }
      } catch { match.throwHint = "The throw could not be completed." }
    } else { match.throwHint = "Pull the wood a little closer before letting go." }
    resetGrip()
  }

  private func resetGrip() {
    if holding { match.cancel() }
    holding = false
    draw = 0
    displacement = .zero
    samples.removeAll(keepingCapacity: true)
  }
}
