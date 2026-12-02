#if os(visionOS)
import Foundation
import KubbPitch
import Observation
import RealityKit

/// A spectator clock over one immutable engine recording. The player's session
/// is never passed in, so replay controls cannot apply an action to their game.
@MainActor @Observable public final class SpatialShotReplay {
  public enum Viewpoint: String, CaseIterable {
    case line = "Throwing line"
    case target = "Target side"
  }
  public enum State { case ready, playing, paused, finished }

  public var viewpoint: Viewpoint = .line
  public private(set) var state: State = .ready
  public let result: String
  private let playback: Playback
  @ObservationIgnored public private(set) var scene: PitchScene
  @ObservationIgnored private(set) var time = 0.0
  private var nextCue = 0
  private let stance, target: SIMD3<Float>
  public let endHash: String

  public init(snapshot: String, action: String, appVersion: String) throws {
    struct Point: Decodable { let x, y: Float }
    struct Aim: Decodable { let stance, target: Point }
    let aim = try JSONDecoder().decode(Aim.self, from: Data(action.utf8))
    let demo = try PitchSession(appVersion: appVersion)
    try demo.restore(snapshot, save: nil)
    try demo.showRecordedThrow(action)
    guard let track = demo.playback else { throw PitchError("Missing recorded throw") }
    playback = track
    scene = demo.scene
    result = track.recording.result.headline ?? "Shot complete"
    let turned = demo.scene.neighboursTurned
    func floorPoint(_ p: Point) -> SIMD3<Float> {
      [turned ? -p.x : p.x, 0, turned ? p.y - 4 : 4 - p.y]
    }
    stance = floorPoint(aim.stance)
    target = floorPoint(aim.target)
    guard simd_distance_squared(target, stance) > 0.000001 else { throw PitchError("Recorded throw has no direction") }
    endHash = try demo.engine.hash()
  }

  public func play() {
    if state == .finished {
      time = 0
      nextCue = 0
      scene.items = playback.pieces(at: 0)
    }
    state = .playing
  }

  public func pause() {
    if state == .playing { state = .paused }
  }

  /// Render at quarter speed, including the original timed wood strikes.
  @discardableResult public func advance(_ dt: Double, feedback: (PitchFeedback) -> Void) -> Bool {
    guard state == .playing, dt > 0 else { return false }
    time = min(playback.recording.duration, time + dt * 0.25)
    scene.items = playback.pieces(at: time)
    while nextCue < playback.feedback.count, playback.feedback[nextCue].time <= time {
      feedback(playback.feedback[nextCue].cue)
      nextCue += 1
    }
    if time == playback.recording.duration { state = .finished }
    return true
  }

  /// Place a recorded spot at the viewer's feet. Only switching viewpoints
  /// changes the transform; playback, body motion and pausing never move it.
  public func placement(at feet: SIMD3<Float>, facing: simd_quatf) -> Transform {
    let forward = simd_normalize(target - stance)
    let right = SIMD3<Float>(-forward.z, 0, forward.x)
    let eye = viewpoint == .line ? stance - 0.55 * forward : target + 1.65 * right
    let toward = target - eye
    let yaw = atan2(toward.x, -toward.z)
    let rotation = facing * simd_quatf(angle: yaw, axis: [0,1,0])
    return Transform(rotation: rotation, translation: feet - rotation.act(eye))
  }
}
#endif
