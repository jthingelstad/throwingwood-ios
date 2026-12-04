import CoreGraphics
import Foundation

// The idle hint as a ghost of the one throw (the web's ghostAt and drawThrowGhost, web PR
// 240 at bd93041): a fingertip beside the heads-up display pulls the knob down to the
// stripes, holds, lets go, and taps as the knob reaches the solid mark; then rests and
// loops. It only draws: the next press takes it away. Under Reduce Motion it is one still
// picture, pulled to the stripes.

extension ThrowHud {
  /// The ghost's timeline, in seconds, and how strongly it draws.
  public struct GhostTune: Sendable {
    public var fadeIn = 0.45  // the fingertip fades in
    public var pull = 1.1  // the eased pull to the stripes' middle
    public var hold = 0.45  // held there, "LET GO"
    public var after = 1.0  // the tap ring, from the knob reaching the solid mark
    public var rest = 0.9  // quiet before it loops
    public var alpha: CGFloat = 0.6  // the ghost display, of the real one
    public var ring: CGFloat = 18  // the tap ring's first radius
    public var ringGrow: CGFloat = 26
    public var tipDown: CGFloat = 21  // the fingertip's radius pressed
    public var tipUp: CGFloat = 24  // and lifted
    public var skin: UInt32 = 0xf4e4d4
  }

  public static let ghostTune = GhostTune()

  /// One step of the ghost, and its words.
  public enum GhostStep: String, Sendable {
    case pull, letGo, tap, done

    public var words: String? {
      switch self {
      case .pull: "PULL DOWN ↓"
      case .letGo: "LET GO"
      case .tap: "TAP ON THE SOLID MARK!"
      case .done: nil
      }
    }
  }

  /// One frame of the ghost: the knob's arm, how far it was pulled, the step, how visible
  /// the fingertip is (0...1), whether it is pressed, the tap ring's progress (0...1) and
  /// the whole ghost's alpha.
  public struct GhostFrame: Equatable, Sendable {
    public var arm: Double
    public var back: Double
    public var step: GhostStep
    public var finger: Double
    public var down: Bool
    public var tap: Double
    public var alpha: Double
  }

  /// The pull the ghost shows: the power band's middle.
  public static func ghostBack(_ d: DialState) -> Double { ((d.powerLo ?? 90) + (d.powerHi ?? 110)) / 2 }
  /// Where the ghost taps: the release band's middle.
  public static func ghostRelease(_ d: DialState) -> Double { ((d.releaseLo ?? 50) + (d.releaseHi ?? 70)) / 2 }

  /// The loop's length for the dial `d`'s bands at `sweep` degrees a second.
  public static func ghostLength(_ d: DialState, sweep: Double = TimedThrow.tune.sweep, tune t: GhostTune = ghostTune)
    -> Double
  {
    t.fadeIn + t.pull + t.hold + (ghostBack(d) + ghostRelease(d)) / sweep + t.after + t.rest
  }

  /// The ghost at `time` s into its loop (it loops by itself).
  public static func ghostAt(
    _ time: Double, _ d: DialState, sweep: Double = TimedThrow.tune.sweep, reduced: Bool = false,
    tune t: GhostTune = ghostTune
  ) -> GhostFrame {
    let back = ghostBack(d), rel = ghostRelease(d)
    if reduced {
      return GhostFrame(arm: -back, back: back, step: .pull, finger: 1, down: true, tap: 0, alpha: 1)
    }
    func ease(_ p: Double) -> Double { p * p * (3 - 2 * p) }
    let len = ghostLength(d, sweep: sweep, tune: t)
    var u = time.truncatingRemainder(dividingBy: len)
    if u < 0 { u += len }
    if u < t.fadeIn {
      return GhostFrame(arm: 0, back: 0, step: .pull, finger: u / t.fadeIn, down: false, tap: 0, alpha: 1)
    }
    u -= t.fadeIn
    if u < t.pull {
      let a = back * ease(u / t.pull)
      return GhostFrame(arm: -a, back: a, step: .pull, finger: 1, down: true, tap: 0, alpha: 1)
    }
    u -= t.pull
    if u < t.hold {
      return GhostFrame(arm: -back, back: back, step: .letGo, finger: 1, down: true, tap: 0, alpha: 1)
    }
    u -= t.hold
    let swing = (back + rel) / sweep
    if u < swing {
      return GhostFrame(
        arm: -back + sweep * u, back: back, step: .tap, finger: max(0, 1 - u / 0.15), down: false, tap: 0, alpha: 1)
    }
    u -= swing
    if u < t.after {
      return GhostFrame(
        arm: rel, back: back, step: .done, finger: max(0, 1 - u / t.after), down: u < 0.15, tap: u / t.after, alpha: 1)
    }
    u -= t.after
    return GhostFrame(arm: rel, back: back, step: .done, finger: 0, down: false, tap: 0, alpha: max(0, 1 - u / 0.3))
  }

  /// The dial the ghost display shows for frame `f`, with the real dial's bands.
  public static func ghostDial(_ d: DialState, _ f: GhostFrame) -> DialState {
    DialState(
      phase: f.step == .tap || f.step == .done ? "swinging" : "winding", arm: f.arm, crank: f.arm, back: f.back,
      deadDeg: 0, overDeg: 0, powerLo: d.powerLo, powerHi: d.powerHi, releaseLo: d.releaseLo,
      releaseHi: d.releaseHi, lastBack: nil, lastStop: nil, crossings: nil, prompt: f.step.words)
  }

  /// Where the fingertip is: beside the bar, `offset` away on the press's side, at the
  /// knob while pulling and at the pull's depth after.
  public static func ghostFinger(_ g: LinearMeter, _ f: GhostFrame, tune t: Tune = tune) -> CGPoint {
    CGPoint(x: g.knobX - beside(g.side, tune: t), y: g.y(arm: f.step == .pull ? f.arm : -f.back))
  }

  /// Draws the ghost's marks (the display at `ghostTune.alpha`, the fingertip, the tap
  /// ring); the words are the app's, from `ghostDial(...).prompt`.
  public static func drawGhost(
    _ ctx: CGContext, _ g: LinearMeter, _ d: DialState, _ f: GhostFrame, alpha: CGFloat = 1, mono: Bool = false,
    tune t: Tune = tune, ghost gt: GhostTune = ghostTune
  ) {
    let a = alpha * CGFloat(f.alpha)
    guard a > 0 else { return }
    draw(ctx, g, ghostDial(d, f), alpha: a * gt.alpha, mono: mono, tune: t)
    let p = ghostFinger(g, f, tune: t)
    ctx.saveGState()
    if f.tap > 0 {
      let r = gt.ring + gt.ringGrow * CGFloat(f.tap)
      ctx.setAlpha(a * CGFloat(1 - f.tap) * 0.9)
      ctx.setStrokeColor(CGColor(gray: 1, alpha: 1))
      ctx.setLineWidth(3)
      ctx.strokeEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
    }
    if f.finger > 0 {
      let r = f.down ? gt.tipDown : gt.tipUp
      let tip = CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)
      ctx.setAlpha(a * CGFloat(f.finger) * (mono ? 1 : 0.8))
      ctx.setFillColor(mono ? CGColor(gray: 1, alpha: 1) : rgb(gt.skin))
      ctx.fillEllipse(in: tip)
      ctx.setAlpha(a * CGFloat(f.finger) * 0.8)
      ctx.setStrokeColor(CGColor(gray: 0, alpha: 1))
      ctx.setLineWidth(2)
      ctx.strokeEllipse(in: tip)
    }
    ctx.restoreGState()
  }
}
