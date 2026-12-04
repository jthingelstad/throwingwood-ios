import Foundation

// The timed throw, the one way a person throws (the owner and Tyler, 2026-12-03, after
// the web's trial: "it is time for us to anchor on that and now figure out how to get to
// a single throwing mechanism (no more clock, linear)"). A port of the web's
// src/game/timed.js, its numbers and its rules: keep the two the same.
//
// Pull back for distance (the finger's travel toward the player winds the arm back),
// let go to start the swing, which sweeps forward at one tempo, and tap to release.
// Nothing new reaches the engine: the throw goes as the touch samples a clean full flick
// from the pulled backswing to the arm angle the sweep had reached at the tap would make
// (kubb-engine session/touch.lua), so the release's error is the player's timing alone.
// The tap is judged on the touch's own time (`UITouch.timestamp`), never a display frame.
//
// One tempo for every throw level (the owner, 2026-12-04): Easy, Standard and Hard
// change only the engine's bars.
//
// Arm degrees as the dial draws them: 0 at six o'clock, the backswing negative, the
// forward swing positive. Pure, with no UIKit, so the Vision Pro and Apple TV can use it.

public struct TimedThrow: Equatable, Sendable {
  public struct Tune: Sendable {
    /// The sweep through the release, degrees a second, at every throw level.
    public var sweep = 400.0
    /// Backswing degrees per short screen edge of pull.
    public var pullPerUnit = 400.0
    public var maxBack = 175.0
    /// A smaller pull lets the piece down instead of swinging.
    public var minBack = 20.0
    /// The sweep past twelve o'clock: the throw is let down (too late).
    public var cap = 180.0
    /// The synthesized forward stroke: a steady full flick, degrees a second.
    public var flickDps = 1300.0
    /// Synthesized samples a second.
    public var hz = 120.0
    /// session/touch.lua: one short edge is 600 arm degrees (kubb-engine tune/touch.lua).
    public var touchDegrees = 600.0
  }
  public static let tune = Tune()

  /// The pull's scale for a press at `y` in a view `size` (the web's Game.pullUnit, web
  /// 1.26.0): `pullPerUnit` degrees per short screen edge, but never so slow that the
  /// whole pull (`maxBack`) needs more room than the view has under the press. Pulling
  /// from low down is quicker; a press at the very foot still has a quarter's room. `size`
  /// is the whole view, as the web's canvas: a finger can pull to the glass's edge.
  public static func pullUnit(y: Double, size: CGSize, tune t: Tune = tune) -> Double {
    let short = Double(min(size.width, size.height))
    let room = max(Double(size.height) - y - 8, short * 0.25 * (t.maxBack / t.pullPerUnit))
    return min(short, room * t.pullPerUnit / t.maxBack)
  }

  public enum Phase: String, Sendable { case pull, swing }

  /// A throw to send, or why nothing is thrown.
  public enum Release: Equatable, Sendable {
    case thrown(back: Double, stop: Double)
    /// The pull was let go before the swing (or never reached `minBack`).
    case pull
    /// Past the cap: let down.
    case late
    /// Tapped before the arm passed six o'clock.
    case early
  }

  /// One touch sample for session/touch.lua: short edges, y + toward the player, t seconds.
  public struct Sample: Equatable, Sendable {
    public enum Phase: String, Sendable { case down, move, up }
    public let phase: Phase, x, y, t: Double
    var json: String { #"{"phase":"\#(phase.rawValue)","x":\#(x),"y":\#(y),"t":\#(t)}"# }
  }

  public let y0: Double
  /// The screen's short edge in the same units as `y0` (points).
  public let unit: Double
  public let t0: TimeInterval
  public let sweep: Double
  public private(set) var back = 0.0
  public private(set) var phase = Phase.pull
  public private(set) var swingAt: TimeInterval?

  public init(y: Double, time: TimeInterval, unit: Double) {
    y0 = y
    t0 = time
    self.unit = max(1, unit)
    sweep = Self.tune.sweep
  }

  /// The pull follows the finger, pausing and easing back allowed.
  public mutating func track(y: Double) {
    guard phase == .pull, y.isFinite else { return }
    let t = Self.tune
    back = max(0, min(t.maxBack, (y - y0) / unit * t.pullPerUnit))
  }

  /// Letting go of the pull: true when the swing starts, false when a short pull is let down.
  @discardableResult public mutating func start(at time: TimeInterval) -> Bool {
    guard phase == .pull, back >= Self.tune.minBack else { return false }
    phase = .swing
    swingAt = time
    return true
  }

  /// The arm at `time`: wound back while pulling, then sweeping forward.
  public func arm(at time: TimeInterval) -> Double {
    guard phase == .swing, let swingAt else { return -back }
    return -back + sweep * max(0, time - swingAt)
  }

  public func late(at time: TimeInterval) -> Bool { phase == .swing && arm(at: time) > Self.tune.cap }

  /// The tap at `time`.
  public func release(at time: TimeInterval) -> Release {
    guard phase == .swing else { return .pull }
    let stop = arm(at: time)
    if stop > Self.tune.cap { return .late }
    if stop < 1 { return .early }
    return .thrown(back: back, stop: stop)
  }

  /// How far the tap was from the middle of the release bar, in ms (+ late); nil without bars.
  public func offMs(stop: Double, releaseLo: Double?, releaseHi: Double?) -> Double? {
    guard let lo = releaseLo, let hi = releaseHi else { return nil }
    return (stop - (lo + hi) / 2) / sweep * 1000
  }

  /// The touch samples for session/touch.lua: down at the origin, wound back to the pull
  /// and held a moment, then a steady forward stroke at `flickDps` to the release angle,
  /// lifted there. The web's timedSamples, sample for sample.
  public static func samples(back: Double, stop: Double) -> [Sample] {
    let t = tune
    let deg = t.touchDegrees
    var out = [
      Sample(phase: .down, x: 0, y: 0, t: 0),
      Sample(phase: .move, x: 0, y: back / deg, t: 0.3),
      Sample(phase: .move, x: 0, y: back / deg, t: 0.4),
    ]
    let travel = back + stop
    let steps = max(2, Int(ceil(travel / t.flickDps * t.hz)))
    for i in 1...steps {
      let arm = -back + travel * Double(i) / Double(steps)
      out.append(
        Sample(
          phase: i == steps ? .up : .move, x: 0, y: -arm / deg,
          t: 0.4 + travel * Double(i) / Double(steps) / t.flickDps))
    }
    return out
  }

  /// The frame `PitchSession` sends: every sample in one `touch` list.
  static func frame(back: Double, stop: Double) -> String {
    #"{"dt":0,"touch":["# + samples(back: back, stop: stop).map(\.json).joined(separator: ",") + "]}"
  }
}

// MARK: - Words and the drawn meter

extension TimedThrow {
  /// The words over the meter while the stroke is held or swinging (the web's timedPrompt).
  public func prompt(dial: DialState) -> String {
    if phase == .swing { return "TAP ON THE SOLID MARK!" }
    if let lo = dial.powerLo, back >= lo {
      return back > (dial.powerHi ?? lo) + 6 ? "EASE OFF ↑" : "LET GO TO SWING!"
    }
    return "PULL DOWN ↓"
  }

  /// The words after a throw or a let-down (the web's timedWords); nil for a throw without
  /// the release bar to measure it against.
  public static func words(_ release: Release, offMs off: Double?) -> String? {
    switch release {
    case .pull: return "PULL FURTHER, THEN LET GO"
    case .late: return "TOO LATE: TAP SOONER"
    case .early: return "TOO EARLY"
    case .thrown:
      guard let off else { return nil }
      let ms = Int(abs(off).rounded())
      return ms < 5 ? "RIGHT ON TIME" : "\(ms) MS \(off > 0 ? "LATE" : "EARLY")"
    }
  }

  /// The idle prompt while the timed throw waits: the engine's WIND BACK is the clock's.
  public static let idlePrompt = "PULL, LET GO, TAP"
}

extension DialState {
  /// The dial as the timed throw draws it (the web's timedDial): the engine hears nothing
  /// until the tap, so the meter is drawn from the stroke, `arm` its arm now.
  public func timed(_ stroke: TimedThrow, arm: Double) -> DialState {
    drawn(
      phase: stroke.phase == .swing ? "swinging" : "winding", arm: arm, back: stroke.back,
      prompt: stroke.prompt(dial: self))
  }

  /// A copy with the drawn fields changed (the bands and marks kept).
  public func drawn(phase: String, arm: Double, back: Double, prompt: String?) -> DialState {
    DialState(
      phase: phase, arm: arm, crank: arm, back: back, deadDeg: deadDeg, overDeg: overDeg,
      powerLo: powerLo, powerHi: powerHi, releaseLo: releaseLo, releaseHi: releaseHi,
      lastBack: lastBack, lastStop: lastStop, crossings: crossings, prompt: prompt)
  }
}
