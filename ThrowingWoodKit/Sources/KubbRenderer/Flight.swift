import Foundation
import KubbEngine
import KubbPitch

/// A throw the engine computes a slice a frame (engine 1.7.0, feature `slices`; kubb-engine
/// docs/SESSION.md "Sliced throws" and docs/CLIENTS.md "1.7.0: sliced throws";
/// docs/RENDER.md "Sliced throws"). The call that makes or applies the throw returns after
/// its first slice; each frame `advance` runs the next (`Engine.sliceBudgetMs`), and the
/// picture plays from the release, never past what is computed, while the tail is worked
/// out. The complete answer is the unsliced call's own, so the recording, the snapshot and
/// the hash are the same whatever the slices: only when the work is done changes.
struct Flight {
  enum Job {
    /// This board's release (`frame` with `slice`): `action` is committed (the trail, the
    /// save, a pitch) once the throw is complete, never before: its snapshot and hash are
    /// refused in flight. `own`: this device's player threw it; `drive`: it was planned as
    /// a drive; `rail`: the header's count before the release.
    case release(action: JSONText, own: Bool, drive: Bool, rail: String?)
    /// SKIP of the computer's turn (`cpuPlay` with `slice`): every throw it has left.
    case cpuPlay
    /// A resignation against the computer playing out the computer's turn before the engine
    /// takes it (`cpuPlay` with `slice`, PitchSession.resignOn).
    case resign
    /// An action from elsewhere (`apply` with `slice`: OnlinePitch's queue): `done` takes
    /// the complete answer.
    case apply(done: @MainActor (String) throws -> Void)
  }
  let job: Job
  /// The throw is drawn while it is computed (`showAt`): a throw, but never a baton to go
  /// or a SKIP, which show nothing until they are complete.
  let shows: Bool
  /// The shown time (s from the release, never past the engine's `computed`), real time
  /// since the release (a burst's age), the pieces the frame before (Spin.swift) and, under
  /// Reduce Motion, the end camera held: all carried into the recording's playback.
  var t = 0.0, realTime = 0.0
  var lastShown: [String: Piece] = [:]
  var heldEnd: Camera?
}

/// `showAt` while a job is in flight: the throw so far (`provisional`, `computed`, `held`
/// past it), or `pending` with nothing to draw (between a job's throws, a baton to go's).
struct FlightShown: Decodable {
  let pending: Bool?, held: Bool?
  let t: Double?, computed: Double?, speed: Double?
  let camera: Camera?, items: [Piece]?, dial: DialState?
  let projectileIds: [String]?
}

/// A job's figures (`flight` in every answer about it): its longest slice so far on the
/// host's clock (ms) and how many slices it took.
public struct FlightFigures: Decodable, Equatable, Sendable {
  public let worstMs: Double?
  public let slices: Int?
  public let steps: Int?
}
