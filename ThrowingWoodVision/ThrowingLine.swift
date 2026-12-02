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
  let direct: Bool
  let target: (SIMD3<Float>) -> Void
  @ViewBuilder let controls: () -> Controls
  @State private var board = SpatialPitch(fullSize: true)
  @State private var player = Entity()
  private var wood: DirectWood { match.lineWood }
  private var flightGuide: DirectFlightGuide { match.lineGuide }
  @State private var stroke = VisionDirectStroke(travel: 0.24, tabletop: false)
  @State private var contact: UInt64?
  @State private var holding = false
  @State private var draw: Float = 0
  @State private var displacement = SIMD3<Float>.zero
  @State private var started = Date.distantPast
  @State private var samples: [VisionMatch.HandSample] = []
  @GestureState private var dragging = false
  @State private var ready = false
  @State private var gamePlacement = Transform()

  var body: some View {
    RealityView { content, attachments in
      content.add(board.root)
      board.root.addChild(flightGuide.root)
      content.add(player)
      player.addChild(wood.root)
      wood.root.position = [0.15, -0.35, -0.50]
      board.root.isEnabled = false
      if let panel = attachments.entity(for: "line-controls") { player.addChild(panel) }
    } update: { _, attachments in
      if let panel = attachments.entity(for: "line-controls") {
        panel.position = [-0.30, -0.23, -0.93]
      }
      let active = contact != nil && contact == match.currentDraw
      wood.update(pitch: match.pitch, offset: active ? displacement : .zero, scale: 1,
                  direct: direct, armed: active && stroke.armed, lean: stroke.lean, bend: stroke.bend,
                  tabletop: false, visible: ready && mayThrow)
      flightGuide.update(direct && active ? match.spatialPreview(stroke) : [], look: match.pitch?.scene.look)
    } attachments: {
      Attachment(id: "line-controls") {
        controls().padding(16).glassBackgroundEffect()
      }
    }
    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global).targetedToEntity(wood.piece)
      .updating($dragging) { _, active, _ in active = true }.onChanged { drag in
      guard mayThrow else { return }
      if !holding {
        guard match.beginDraw() else { return }
        started = drag.time
        contact = match.currentDraw
        stroke.start(at: drag.time)
        holding = true
      }
      record(drag)
    }.onEnded { drag in
      guard holding else { return }
      record(drag)
      finishGrip(at: drag.time)
    })
    .simultaneousGesture(SpatialTapGesture().targetedToAnyEntity().onEnded { tap in
      guard !holding, tap.entity.name == "Pitch" else { return }
      target(tap.convert(tap.location3D, from: .local, to: board.root))
    })
    .onChange(of: match.replay?.viewpoint) { placePitch() }
    .onChange(of: dragging) { if !dragging && holding { resetGrip() } }
    .onChange(of: mayThrow) { if !mayThrow { match.cancel() } }
    .onChange(of: direct) { match.cancel() }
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
        gamePlacement = board.root.transform
        try board.update(game.scene, effects: game.effects)
        try await board.prepareSound()
        board.root.isEnabled = true
        match.lineBoard = board
        ready = true
        placePitch()
        try match.refresh()
        while !Task.isCancelled { try await Task.sleep(for: .seconds(60)) }
      } catch is CancellationError {
      } catch {
        match.throwHint = "The throwing line could not be placed. Return to tabletop and try again."
      }
    }
  }

  private func placePitch() {
    guard ready else { return }
    let feet = SIMD3<Float>(player.position.x, 0, player.position.z)
    board.root.transform = match.replay?.placement(at: feet, facing: player.orientation) ?? gamePlacement
  }

  private func record(_ drag: EntityTargetValue<DragGesture.Value>) {
    guard contact != nil, contact == match.currentDraw else { return }
    let from = drag.convert(drag.startLocation3D, from: .global, to: player)
    let to = drag.convert(drag.location3D, from: .global, to: player)
    displacement = to - from
    if direct {
      stroke.record(displacement, at: drag.time)
      return
    }
    draw = max(draw, displacement.z)
    let t = drag.time.timeIntervalSince(started)
    if t <= 4 {
      samples.append(.init(offset: CGPoint(x: Double(displacement.x) / 0.45,
                                           y: Double(displacement.z) / 0.45), time: t))
    }
  }

  private func finishGrip(at time: Date) {
    defer { resetGrip() }
    guard mayThrow, contact != nil, contact == match.currentDraw else { return }
    if direct {
      do { try match.releaseDirect(stroke) }
      catch { match.throwHint = "The throw could not be completed." }
      return
    }
    if draw >= 0.02 {
      do {
        if displacement.z < -0.012 && time.timeIntervalSince(started) <= 4 {
          try match.releaseSwing(samples)
        } else {
          try match.release(strength: Double(draw / 0.20))
        }
      } catch { match.throwHint = "The throw could not be completed." }
    } else { match.throwHint = "Pull the wood a little closer before letting go." }
  }

  private func resetGrip() {
    if contact != nil, contact == match.currentDraw { match.cancel() }
    contact = nil
    holding = false
    draw = 0
    displacement = .zero
    samples.removeAll(keepingCapacity: true)
  }
}
