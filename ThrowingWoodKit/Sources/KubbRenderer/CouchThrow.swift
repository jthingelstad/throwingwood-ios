import CoreGraphics
import Foundation
import KubbEngine
import simd

// The timed throw from the sofa (the Apple TV, docs/TVOS.md "Playing on the TV"): the
// same pull, swing and release as the iPhone (TimedThrow.swift, its numbers unchanged),
// from a Siri Remote or a game controller. Pull back for distance, let go to start the
// swing, press to release on the solid mark.
//
// - Siri Remote: swipe down on the clickpad to pull, lift the finger to start the swing,
//   click to release.
// - A game controller: the right trigger's depth is the pull, letting it go starts the
//   swing, A releases.
//
// A TV shows each frame late (its picture processing), and a remote's click reaches the
// app a little late too, so every release is judged at its own time less the TV's lag,
// measured once by `LatencyCheck` and kept on the device. Pure, with no UIKit or
// GameController, so the kit's tests hold every number.

/// The sofa throw's numbers: change them here.
public enum CouchTune {
  /// Points of downward travel on the Siri Remote's clickpad for the whole pull (175°).
  /// tvOS reports the clickpad as an indirect touch, about the screen's width for a swipe
  /// across the whole surface, so this is about two thirds of a swipe down the pad.
  public static let remoteFull = 500.0
  /// A touch is not a pull until it has come this far down (a click's own touch, a rest).
  public static let remoteStart = 14.0
  /// The trigger's depth (0 to 1) that begins a pull.
  public static let triggerOn = 0.08
  /// Under this depth the trigger has been let go: the swing starts.
  public static let triggerOff = 0.04
  /// Letting go of a trigger takes a moment and passes through the shallower depths: the
  /// pull is the deepest of this last stretch, in s.
  public static let triggerPeak = 0.12
  /// An inkast has no standing target: left and right move its ring this far across, m.
  public static let kubbStep = 0.5
}

/// A pull on the Siri Remote's clickpad: the finger's travel down from where it touched.
public struct RemotePull: Equatable, Sendable {
  /// TimedThrow's unit for `CouchTune.remoteFull` points to the whole pull.
  public static let unit = CouchTune.remoteFull * TimedThrow.tune.pullPerUnit / TimedThrow.tune.maxBack

  private var origin: (y: Double, t: TimeInterval)?
  public private(set) var stroke: TimedThrow?

  public init() {}

  public static func == (a: RemotePull, b: RemotePull) -> Bool {
    a.stroke == b.stroke && a.origin?.y == b.origin?.y && a.origin?.t == b.origin?.t
  }

  /// A finger down at `y` (points, down positive).
  public mutating func began(y: Double, at t: TimeInterval) {
    guard stroke == nil else { return }
    origin = (y, t)
  }

  /// The finger at `y`: the pull begins once it has come `remoteStart` down, from the
  /// highest it has been since it touched (so the pull counts all its travel, and a finger
  /// that lands and first goes up, or a first report from the Siri Remote's pad that has only
  /// its x yet, starts no shorter pull). True when this sample began the pull.
  @discardableResult public mutating func moved(y: Double, at t: TimeInterval) -> Bool {
    if var s = stroke {
      s.track(y: y)
      stroke = s
      return false
    }
    guard var o = origin else { return false }
    if y < o.y {
      o = (y, t)
      origin = o
    }
    guard y - o.y >= CouchTune.remoteStart else { return false }
    var s = TimedThrow(y: o.y, time: o.t, unit: Self.unit)
    s.track(y: y)
    stroke = s
    return true
  }

  /// The finger lifted: the stroke to swing, or nil (no pull was begun). Clears the pull.
  public mutating func lifted() -> TimedThrow? {
    defer {
      origin = nil
      stroke = nil
    }
    return stroke
  }

  public mutating func cancel() {
    origin = nil
    stroke = nil
  }
}

/// The Siri Remote's clickpad read through GameController (the remote's `microGamepad`, its
/// dpad in absolute values, -1 to 1 across the pad, up positive), as the touch phases and
/// points `RemotePull` takes. tvOS does not always hand a SwiftUI screen the remote's
/// touches (the TV's match sat on its first throw, 2026-12-04), and GameController reads the
/// pad whatever holds the focus. A finger is down while the dpad is off its rest at (0, 0)
/// (`touched` nil, as the TV passes it), or while a touch report says so. On a real Siri
/// Remote under tvOS 27 the touch surface's button is not the finger: it turns on and off
/// with the click, so the TV does not read it (2026-12-05: a pull began only when the pad was
/// clicked and then swiped, and a swipe alone did nothing; the TV never gets UIKit's touches
/// either).
public struct PadTouch: Equatable, Sendable {
  public enum Event: Equatable, Sendable {
    case began(y: Double)
    case moved(y: Double)
    case ended(y: Double)
  }
  /// Points of `RemotePull` travel for one unit of the pad's -1 to 1 (the whole pad is two):
  /// `CouchTune.remoteFull` is about two thirds of a swipe down the pad, as on the touch path.
  public static let pointsPerUnit = CouchTune.remoteFull / (2 * 2 / 3)

  public private(set) var down = false
  private var last = 0.0
  /// A touch's first report had its x alone (y exactly 0): the touch begins at the next.
  private var firstHalf = false

  public init() {}

  /// The pad's y (up positive) as RemotePull's y (points, down positive).
  public static func y(_ padY: Double) -> Double { -padY * pointsPerUnit }

  /// The dpad moved to (x, y); `touched` is the touch surface's report, nil where the remote
  /// gives none.
  public mutating func dpad(x: Double, y: Double, touched: Bool?) -> Event? {
    guard x.isFinite, y.isFinite else { return nil }
    let on = touched ?? (x != 0 || y != 0)
    let p = Self.y(y)
    if !on { firstHalf = false }
    if on && !down {
      // the Siri Remote reports a touchdown's x and then its y: a first report at y 0 is
      // half a position, and beginning there would make the y that follows a swipe
      if touched == nil, y == 0, !firstHalf {
        firstHalf = true
        return nil
      }
      firstHalf = false
      down = true
      last = p
      return .began(y: p)
    }
    if !on && down {
      down = false
      // a remote with no touch report springs to (0, 0) as the finger lifts: the lift is
      // where the finger last was, not the rest
      return .ended(y: touched == nil ? last : p)
    }
    guard down else { return nil }
    last = p
    return .moved(y: p)
  }

  /// The touch surface's own report changed (a remote that has one). A touch begins at the
  /// pad's first position under the finger (`dpad`), never at the last finger's: only the
  /// lift is taken from here, for a finger that leaves without moving the dpad.
  public mutating func touched(_ on: Bool) -> Event? {
    guard !on, down else { return nil }
    down = false
    return .ended(y: last)
  }

  public mutating func cancel() {
    down = false
    firstHalf = false
  }
}

/// A pull on a game controller's right trigger: its depth winds the arm back, a full press
/// the whole pull.
public struct TriggerPull: Equatable, Sendable {
  public enum Event: Equatable, Sendable {
    /// The trigger went in at `at`: a pull begins.
    case began(at: TimeInterval)
    /// The trigger's depth now.
    case moved(depth: Double)
    /// The trigger was let go at `at`, its pull the deepest of the last moment.
    case letGo(depth: Double, at: TimeInterval)
  }

  /// TimedThrow's unit for a depth in thousandths (a full press, 1000, is the whole pull).
  public static let unit = 1000 * TimedThrow.tune.pullPerUnit / TimedThrow.tune.maxBack

  public private(set) var held = false
  private var recent: [Double] = []
  private var times: [TimeInterval] = []

  public init() {}

  /// The trigger at `depth` (0 to 1) at time `t`.
  public mutating func update(_ depth: Double, at t: TimeInterval) -> Event? {
    let d = max(0, min(1, depth))
    if !held {
      guard d >= CouchTune.triggerOn else { return nil }
      held = true
      recent = [d]
      times = [t]
      return .began(at: t)
    }
    if d <= CouchTune.triggerOff {
      // the deepest the trigger stood in the window: a sample inside it, or the one before
      // it, held into it (a controller sends nothing while the trigger is held still)
      let start = t - CouchTune.triggerPeak
      var before = 0.0
      var inside = 0.0
      for (depth, time) in zip(recent, times) {
        if time <= start { before = depth } else { inside = max(inside, depth) }
      }
      let peak = max(before, inside)
      held = false
      recent = []
      times = []
      return .letGo(depth: peak, at: t)
    }
    recent.append(d)
    times.append(t)
    // only the last sample before the window can still be held into it
    while times.count > 1, times[1] <= t - CouchTune.triggerPeak {
      times.removeFirst()
      recent.removeFirst()
    }
    return .moved(depth: d)
  }

  public mutating func cancel() {
    held = false
    recent = []
    times = []
  }

  /// The stroke the trigger's depth makes, begun at `t`.
  public static func stroke(at t: TimeInterval) -> TimedThrow { TimedThrow(y: 0, time: t, unit: unit) }
  /// The stroke's `y` for a depth.
  public static func y(_ depth: Double) -> Double { depth * 1000 }
}

/// The TV's lag, measured with the remote: the arm sweeps past a mark `passes` times at the
/// throw's own tempo, the player clicks as it crosses, and the lag is the median of the
/// last `counted` clicks' offsets, capped. Clicks that spread wide say the TV's picture is
/// processed unevenly (game mode helps). Required before the first throw on a TV, and
/// again from Settings; kept on the device.
public struct LatencyCheck: Equatable, Sendable {
  public struct Tune: Sendable {
    public var passes = 8
    /// The last this many clicks make the correction (the first two are for getting the feel).
    public var counted = 6
    /// The largest correction, s.
    public var cap = 0.25
    /// Clicks whose middle spread (the median distance from their median) is wider than this
    /// are uneven, s.
    public var wide = 0.015
    /// Where each pass's arm starts and ends, and the mark it crosses, in the meter's arm
    /// degrees (the mark where a throw's release band usually sits).
    public var from = -60.0
    public var to = 180.0
    public var mark = 60.0
    /// s before the first pass, and between the end of one pass and the next.
    public var lead = 1.0
    public var rest = 0.9
    /// A click this near a pass's mark counts for it, s (more than the cap: a late TV's
    /// clicks still land).
    public var window = 0.4
  }
  public static let tune = Tune()

  public struct Result: Equatable, Sendable {
    /// Seconds to take off every release's time on this TV.
    public let correction: Double
    /// The clicks' middle spread, s.
    public let spread: Double
    /// The clicks were uneven: the TV's game mode may help.
    public let wide: Bool
    /// The counted clicks' offsets from the mark, s (+ late).
    public let offsets: [Double]
  }

  public let start: TimeInterval
  public let sweep: Double
  public private(set) var offsets: [Double?]

  public init(start: TimeInterval) {
    self.start = start
    sweep = TimedThrow.tune.sweep
    offsets = Array(repeating: nil, count: Self.tune.passes)
  }

  private var travel: Double { (Self.tune.to - Self.tune.from) / sweep }
  private var period: Double { travel + Self.tune.rest }

  /// When pass `i` begins.
  public func passStart(_ i: Int) -> TimeInterval { start + Self.tune.lead + Double(i) * period }
  /// When pass `i`'s arm crosses the mark.
  public func markTime(_ i: Int) -> TimeInterval { passStart(i) + (Self.tune.mark - Self.tune.from) / sweep }

  /// The pass under way at `t` (counting the rest after it), or nil before the first and
  /// after the last.
  public func pass(at t: TimeInterval) -> Int? {
    let i = Int(floor((t - start - Self.tune.lead) / period))
    return i >= 0 && i < Self.tune.passes ? i : nil
  }

  /// The arm at `t`, the meter's degrees, while a pass sweeps; nil at rest.
  public func arm(at t: TimeInterval) -> Double? {
    guard let i = pass(at: t) else { return nil }
    let local = t - passStart(i)
    guard local <= travel else { return nil }
    return Self.tune.from + sweep * local
  }

  /// A click at `t`: it counts for the nearest pass whose mark is within the window and
  /// has no click yet. True when it counted.
  @discardableResult public mutating func click(at t: TimeInterval) -> Bool {
    let near = (0..<Self.tune.passes).filter { offsets[$0] == nil && abs(t - markTime($0)) <= Self.tune.window }
    guard let i = near.min(by: { abs(t - markTime($0)) < abs(t - markTime($1)) }) else { return false }
    offsets[i] = t - markTime(i)
    return true
  }

  /// Every pass has gone by (the last mark's window too).
  public func done(at t: TimeInterval) -> Bool { t > markTime(Self.tune.passes - 1) + Self.tune.window }

  /// The clicks counted so far.
  public var clicks: Int { offsets.compactMap { $0 }.count }

  /// The correction from the last `counted` clicks; nil while too few have been made.
  public var result: Result? { Self.result(offsets.compactMap { $0 }) }

  public static func result(_ all: [Double]) -> Result? {
    let t = tune
    guard all.count >= t.counted else { return nil }
    let used = Array(all.suffix(t.counted))
    let mid = median(used)
    let spread = median(used.map { abs($0 - mid) })
    return Result(correction: min(t.cap, max(0, mid)), spread: spread, wide: spread > t.wide, offsets: used)
  }

  /// The check's meter: no power band, the solid mark at `tune.mark` (a few degrees
  /// wide, as a throw's release band at its narrowest), the knob swinging at `arm`.
  public static func dial(arm: Double) -> DialState {
    let m = tune.mark
    return DialState(
      phase: "swinging", arm: arm, crank: arm, back: -tune.from, deadDeg: 0, overDeg: 180, powerLo: nil, powerHi: nil,
      releaseLo: m - 2, releaseHi: m + 2, lastBack: nil, lastStop: nil, crossings: nil, prompt: nil)
  }

  static func median(_ xs: [Double]) -> Double {
    let s = xs.sorted()
    guard !s.isEmpty else { return 0 }
    return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
  }
}

extension PitchSession {
  /// A match against the computer on the TV: the engine's own rules on `scene`'s card
  /// (as the headset's), the computer at `level`, and raising automatic, since the remote
  /// has no ends to pick or ground to place a kubb on. Not kept: leaving ends it.
  public func startCouchSolo(name: String, scene: String, level: String, throw choice: String?) throws {
    var picks = options.choosing(scene: scene, options.defaults)
    picks["computer"] = level
    picks["raising"] = "auto"
    try startSolo(name: name, selections: picks, throw: choice, save: nil)
  }

  /// The remote's left and right: the aim moves to the next standing target across the
  /// screen (`step` -1 left, +1 right, round the ends), snapped as a tap on it snaps. The
  /// field and base kubbs are the targets; the king only when it is the shot. An inkast has
  /// no standing target: its ring moves `CouchTune.kubbStep` across.
  public func stepTarget(_ step: Int, size: CGSize) throws {
    guard canAim, step != 0, size.width > 0 else { return }
    let p = scene.projection(size, camera)
    if need?.setup?.projectile == "kubb" {
      guard let m = scene.marker,
        let here = p.project(V3(m.x, m.y, p.height(m.x, m.y))),
        let across = p.project(V3(m.x + 1, m.y, p.height(m.x + 1, m.y)))
      else { return }
      let right: Double = across.x >= here.x ? 1 : -1
      let x = m.x + right * Double(step.signum()) * CouchTune.kubbStep
      try replan("setTarget", #"{"x":\#(x),"y":\#(m.y),"snap":false}"#)
      return
    }
    let king = need?.setup?.kingShot == true
    func standing(_ kinds: Set<String>) -> [(x: Double, y: Double, screen: Double)] {
      scene.items.compactMap { piece in
        guard kinds.contains(piece.kind), piece.rotation.act(V3(0, 0, 1)).z > 0.9, piece.y > 0.5,
          let foot = p.project(V3(piece.x, piece.y, p.height(piece.x, piece.y)))
        else { return nil }
        return (piece.x, piece.y, Double(foot.x))
      }
    }
    var targets = standing(king ? ["king"] : ["kubb"])
    if targets.isEmpty { targets = standing(["kubb", "king"]) }
    guard !targets.isEmpty else { return }
    targets.sort { $0.screen < $1.screen }
    let n = targets.count
    var next: Int
    if let m = scene.marker,
      let i = targets.indices.min(by: {
        hypot(targets[$0].x - m.x, targets[$0].y - m.y) < hypot(targets[$1].x - m.x, targets[$1].y - m.y)
      }), hypot(targets[i].x - m.x, targets[i].y - m.y) < 0.3
    {
      next = ((i + step.signum()) % n + n) % n
    } else if let m = scene.marker, let here = p.project(V3(m.x, m.y, p.height(m.x, m.y))) {
      // aimed at the ground: the nearest target that way across the screen
      let x = Double(here.x)
      next = step > 0 ? (targets.firstIndex { $0.screen > x } ?? 0) : (targets.lastIndex { $0.screen < x } ?? n - 1)
    } else {
      next = step > 0 ? 0 : n - 1
    }
    let t = targets[next]
    try replan("setTarget", #"{"x":\#(t.x),"y":\#(t.y),"snap":true}"#)
  }
}
