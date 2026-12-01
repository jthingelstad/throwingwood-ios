import ARKit
import KubbRenderer
import QuartzCore
import RealityKit
import SwiftUI

/// Hand positions stay in this process. Only the ordinary engine throw can be saved or shared.
@MainActor @Observable
final class TrackedThrow {
  var pitch: PitchSession?
  weak var online: OnlinePitch?
  func applyStroke(_ phase: PitchSession.StrokePhase, offset: CGPoint, time: Double, contact: UInt64) throws {
    if let online { try online.applyStroke(phase, offset: offset, time: time, contact: contact) }
    else { try pitch?.applyStroke(phase, offset: offset, time: time, contact: contact) }
  }

  var isOpen = false
  var wantsHands = false
  var lineBoard: SpatialPitch?
  var world: WorldTrackingProvider?
  var session: ARKitSession?

  func closeLine() {
    cancel()
    wantsHands = false
    lineBoard = nil
    isOpen = false
  }
  var prompt = ""
  var available = false
  var armed = false
  var updateBoard: (() throws -> Void)?
  private var stroke: Stroke?
  private var openHands: Set<UUID> = []
  private var lastSample = 0.0
  private struct Stroke {
    let hand: UUID, contact: UInt64, start: SIMD3<Float>, time: Double
    let forward, right: SIMD3<Float>
  }

  func arm() {
    guard available, pitch?.canAim == true else { return }
    openHands.removeAll()
    armed = true
    prompt = "Open your hand, pinch, swing back and forward, then let go."
  }

  func cancel() {
    if let stroke, let pitch, pitch.isMeterContact(stroke.contact) { try? pitch.cancelInput() }
    armed = false
    self.stroke = nil
    openHands.removeAll()
  }

  func run() async {
    defer {
      cancel()
      available = false
    }
    let hands = HandTrackingProvider()
    guard HandTrackingProvider.isSupported, let session, let world else {
      prompt = "Tracked throws require Vision Pro. Use the pull-and-release control."
      return
    }
    guard await session.requestAuthorization(for: [.handTracking])[.handTracking] == .allowed else {
      prompt = "Hand tracking is off. Use the pull-and-release control."
      return
    }
    do {
      try Task.checkCancellation()
      try await session.run([world, hands])
      available = true
      prompt = "Select Arm throw when you’re ready."
      for await update in hands.anchorUpdates {
        try Task.checkCancellation()
        guard armed, let pitch else { continue }
        let hand = update.anchor
        if let stroke, stroke.hand != hand.id { continue }
        guard update.event != .removed, hand.isTracked, let skeleton = hand.handSkeleton else {
          lost(hand.id)
          continue
        }
        let index = skeleton.joint(.indexFingerTip), thumb = skeleton.joint(.thumbTip)
        guard index.isTracked, thumb.isTracked else {
          lost(hand.id)
          continue
        }
        let tip = index.anchorFromJointTransform.columns.3
        let other = thumb.anchorFromJointTransform.columns.3
        let gap = simd_length(tip - other)
        let handPosition = hand.originFromAnchorTransform * ((tip + other) / 2)
        let point = SIMD3(handPosition.x, handPosition.y, handPosition.z)
        if let stroke {
          guard update.timestamp - lastSample < 0.18, pitch.isMeterContact(stroke.contact) else {
            lost(hand.id)
            continue
          }
          let travel = point - stroke.start
          let offset = CGPoint(x: Double(simd_dot(travel, stroke.right)) / 0.45,
                               y: -Double(simd_dot(travel, stroke.forward)) / 0.45)
          let lifted = gap > 0.032
          try applyStroke(lifted ? .up : .move, offset: offset, time: update.timestamp - stroke.time,
                                contact: stroke.contact)
          try updateBoard?()
          if lifted || !pitch.isMeterContact(stroke.contact) {
            self.stroke = nil
            armed = false
            prompt = "Select Arm throw for the next throw."
          }
        } else if gap > 0.032 {
          openHands.insert(hand.id)
        } else if gap < 0.022, openHands.contains(hand.id),
                  let head = world.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()) {
          let back = head.originFromAnchorTransform.columns.2
          let forward = SIMD3(-back.x, 0, -back.z)
          guard simd_length(forward) > 0.25, let contact = pitch.beginMeterInput() else { continue }
          let direction = simd_normalize(forward)
          stroke = Stroke(hand: hand.id, contact: contact, start: point, time: update.timestamp,
                          forward: direction, right: simd_cross(direction, [0,1,0]))
          try applyStroke(.down, offset: .zero, time: 0, contact: contact)
          prompt = "Swing back, then forward. Open your pinch to release."
        }
        lastSample = update.timestamp
      }
    } catch is CancellationError {
    } catch {
      prompt = "Tracking stopped. Use the pull-and-release control."
    }
  }

  func cancelStaleSample(at time: TimeInterval) {
    if let stroke, time - lastSample > 0.18 { lost(stroke.hand) }
  }

  private func lost(_ hand: UUID) {
    openHands.remove(hand)
    guard stroke?.hand == hand else { return }
    cancel()
    prompt = "Tracking lost. Select Arm throw to try again."
  }
}
