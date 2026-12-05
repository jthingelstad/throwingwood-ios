import CoreGraphics
import Foundation
import Testing

@testable import KubbRenderer

/// The timed throw from the sofa (CouchThrow.swift): the Siri Remote's swipe and the
/// trigger's depth as the pull, the TV's lag measured and taken off, and the remote's
/// left and right stepping between targets.
@MainActor struct CouchThrowTests {
  @Test func aSwipeDownThePadIsThePull() throws {
    var pull = RemotePull()
    pull.began(y: 100, at: 1)
    let early = pull.moved(y: 100 + CouchTune.remoteStart - 1, at: 1.05)
    #expect(!early)
    #expect(pull.stroke == nil, "a click's own touch is not a pull")
    let began = pull.moved(y: 100 + CouchTune.remoteStart, at: 1.1)
    #expect(began)
    let first = try #require(pull.stroke)
    // the pull counts from where the finger touched, and began at that moment
    #expect(abs(first.back - CouchTune.remoteStart / CouchTune.remoteFull * TimedThrow.tune.maxBack) < 1e-9)
    #expect(first.t0 == 1)
    pull.moved(y: 100 + CouchTune.remoteFull / 2, at: 1.3)
    #expect(abs((pull.stroke?.back ?? 0) - TimedThrow.tune.maxBack / 2) < 1e-9)
    pull.moved(y: 100 + CouchTune.remoteFull * 2, at: 1.4)
    #expect(pull.stroke?.back == TimedThrow.tune.maxBack)
    let up = pull.lifted()
    var lifted = try #require(up)
    #expect(pull.stroke == nil)
    let swung = lifted.start(at: 1.5)
    #expect(swung)
    // a tap with no swipe lifts nothing
    pull.began(y: 300, at: 2)
    let none = pull.lifted()
    #expect(none == nil)
  }

  /// A real Siri Remote (2026-12-05, tvOS 27): the pad's first report has only its x, so the
  /// touch begins at y 0 before the finger's own y arrives, here higher up the pad. The pull
  /// counts from the highest point, not that first half report.
  @Test func aPullCountsFromTheHighestPointSinceTheTouch() throws {
    var pad = PadTouch()
    var pull = RemotePull()
    var t = 1.0
    func feed(_ e: PadTouch.Event?) {
      switch e {
      case .began(let y)?: pull.began(y: y, at: t)
      case .moved(let y)?: pull.moved(y: y, at: t)
      case .ended(let y)?: pull.moved(y: y, at: t)
      case nil: break
      }
    }
    feed(pad.dpad(x: -0.25, y: 0, touched: nil))
    feed(pad.dpad(x: -0.25, y: 0.36, touched: nil))
    for y in stride(from: 0.27, through: -0.62, by: -0.1) {
      t += 0.015
      feed(pad.dpad(x: -0.2, y: y, touched: nil))
    }
    let last = -0.53
    feed(pad.dpad(x: 0, y: last, touched: nil))
    t += 0.015
    let lift = pad.dpad(x: 0, y: 0, touched: nil)
    #expect(lift == .ended(y: PadTouch.y(last)), "the rest at (0, 0) is the lift where the finger was")
    feed(lift)
    let up = pull.lifted()
    let stroke = try #require(up)
    let travel = PadTouch.y(last) - PadTouch.y(0.36)
    #expect(abs(stroke.back - min(1, travel / CouchTune.remoteFull) * TimedThrow.tune.maxBack) < 1e-6)
  }

  /// The same on the lower half: a finger that lands low and stays (or clicks the ring's
  /// bottom edge) is no pull, though its y arrives after an x-only report at y 0.
  @Test func aTouchdownLowOnThePadIsNoPull() {
    var pad = PadTouch()
    #expect(pad.dpad(x: -0.25, y: 0, touched: nil) == nil, "half a position begins nothing")
    #expect(pad.dpad(x: -0.25, y: -0.5, touched: nil) == .began(y: PadTouch.y(-0.5)))
    #expect(pad.dpad(x: -0.25, y: -0.5, touched: nil) == .moved(y: PadTouch.y(-0.5)))
    #expect(pad.dpad(x: 0, y: -0.5, touched: nil) == .moved(y: PadTouch.y(-0.5)))
    #expect(pad.dpad(x: 0, y: 0, touched: nil) == .ended(y: PadTouch.y(-0.5)))
    var pull = RemotePull()
    pull.began(y: PadTouch.y(-0.5), at: 0)
    pull.moved(y: PadTouch.y(-0.5), at: 0.1)
    #expect(pull.lifted() == nil, "a finger that did not move is no pull")
  }

  @Test func theTriggersDepthIsThePullAndLettingGoKeepsItsDeepest() throws {
    var t = TriggerPull()
    do { let e = t.update(CouchTune.triggerOn / 2, at: 0); #expect(e == nil) }
    do { let e = t.update(0.3, at: 0.1); #expect(e == .began(at: 0.1)) }
    do { let e = t.update(0.9, at: 0.3); #expect(e == .moved(depth: 0.9)) }
    // let go: the trigger springs back through the shallower depths in a few samples
    do { let e = t.update(0.6, at: 0.33); #expect(e == .moved(depth: 0.6)) }
    do { let e = t.update(0.2, at: 0.36); #expect(e == .moved(depth: 0.2)) }
    do { let e = t.update(0.01, at: 0.38); #expect(e == .letGo(depth: 0.9, at: 0.38)) }
    #expect(!t.held)
    var s = TriggerPull.stroke(at: 0.1)
    s.track(y: TriggerPull.y(1))
    #expect(s.back == TimedThrow.tune.maxBack, "a full press is the whole pull")
    s.track(y: TriggerPull.y(0.9))
    #expect(abs(s.back - 0.9 * TimedThrow.tune.maxBack) < 1e-9)
    // a pull eased off slowly is its depth at the end, as easing back on the glass is
    do { let e = t.update(0.5, at: 1); #expect(e == .began(at: 1)) }
    for (i, d) in [0.4, 0.3, 0.2, 0.1, 0.05].enumerated() { _ = t.update(d, at: 1.2 + Double(i) * 0.1) }
    do { let e = t.update(0.0, at: 1.8); #expect(e == .letGo(depth: 0.05, at: 1.8)) }
    // a full press held still sends nothing until the release: the held depth counts
    // (Codex on PR #149)
    do { let e = t.update(1.0, at: 3); #expect(e == .began(at: 3)) }
    _ = t.update(0.6, at: 5)
    _ = t.update(0.2, at: 5.03)
    do { let e = t.update(0, at: 5.06); #expect(e == .letGo(depth: 1.0, at: 5.06)) }
  }

  private func clicked(_ offsets: [Double]) -> LatencyCheck {
    var c = LatencyCheck(start: 100)
    for (i, o) in offsets.enumerated() { c.click(at: c.markTime(i) + o) }
    return c
  }

  @Test func theLagIsTheMedianOfTheLastSixClicks() throws {
    let tune = LatencyCheck.tune
    #expect(tune.passes == 8 && tune.counted == 6 && tune.cap == 0.25)
    var c = LatencyCheck(start: 100)
    // the arm crosses the mark at the throw's tempo
    #expect(abs((c.arm(at: c.markTime(3)) ?? 0) - tune.mark) < 1e-9)
    #expect(abs((c.arm(at: c.markTime(3) + 0.1) ?? 0) - tune.mark - TimedThrow.tune.sweep * 0.1) < 1e-9)
    let dial = LatencyCheck.dial(arm: tune.mark)
    #expect(dial.releaseLo! < tune.mark && dial.releaseHi! > tune.mark && dial.powerLo == nil)
    #expect(c.arm(at: 100) == nil && c.pass(at: 100) == nil)
    #expect(c.pass(at: c.markTime(7)) == 7)
    #expect(c.result == nil)
    let far = c.click(at: c.markTime(0) - 1)
    #expect(!far, "a click far from any mark")
    // the first two clicks are the feel; the last six make it
    c = clicked([0.3, -0.2, 0.08, 0.08, 0.09, 0.07, 0.08, 0.08])
    let r = try #require(c.result)
    #expect(abs(r.correction - 0.08) < 1e-9)
    #expect(r.spread < 0.01 && !r.wide)
    #expect(c.done(at: c.markTime(7) + 0.5))
    #expect(!c.done(at: c.markTime(7)))
  }

  @Test func theLagIsCappedNeverBelowNothingAndUnevenClicksSaySo() throws {
    #expect(clicked(Array(repeating: 0.35, count: 8)).result?.correction == 0.25)
    #expect(clicked(Array(repeating: -0.05, count: 8)).result?.correction == 0)
    let uneven = try #require(clicked([0.05, 0.11, 0.05, 0.11, 0.05, 0.11, 0.05, 0.11]).result)
    #expect(abs(uneven.correction - 0.08) < 1e-9)
    #expect(uneven.wide)
    // a pass without a click: the last six clicks still make it, from seven
    var c = LatencyCheck(start: 0)
    for i in 1..<8 { c.click(at: c.markTime(i) + 0.1) }
    #expect(c.clicks == 7 && abs((c.result?.correction ?? 0) - 0.1) < 1e-9)
    // too few
    c = LatencyCheck(start: 0)
    for i in 0..<5 { c.click(at: c.markTime(i)) }
    #expect(c.result == nil)
    // one click a pass
    c = LatencyCheck(start: 0)
    let one = c.click(at: c.markTime(0))
    let two = c.click(at: c.markTime(0) + 0.01)
    #expect(one && !two)
  }

  /// Left and right go round the standing kubbs across the screen, each aim on a kubb.
  @Test func leftAndRightStepBetweenTheKubbs() throws {
    let pitch = try PracticePitch(appVersion: "test")
    let size = CGSize(width: 1920, height: 1080)
    var seen: [String] = []
    func here() -> String { pitch.scene.marker.map { String(format: "%.2f,%.2f", $0.x, $0.y) } ?? "" }
    let kubbs = pitch.scene.items.filter { $0.kind == "kubb" && $0.y > 0.5 }.map { String(format: "%.2f,%.2f", $0.x, $0.y) }
    #expect(kubbs.count >= 2)
    for _ in 0..<kubbs.count {
      try pitch.stepTarget(1, size: size)
      seen.append(here())
    }
    #expect(Set(seen).count == kubbs.count, "every kubb once: \(seen)")
    #expect(Set(seen).isSubset(of: Set(kubbs)), "\(seen) on \(kubbs)")
    try pitch.stepTarget(1, size: size)
    #expect(here() == seen[0], "round the ends")
    try pitch.stepTarget(-1, size: size)
    #expect(here() == seen[kubbs.count - 1])
    // and across the screen in order
    let p = pitch.scene.projection(size, pitch.camera)
    let xs = seen.compactMap { s -> Double? in
      let v = s.split(separator: ",").compactMap { Double($0) }
      return p.project(V3(v[0], v[1], p.height(v[0], v[1]))).map { Double($0.x) }
    }
    // from wherever it started, left to right and round
    let low = try #require(xs.indices.min { xs[$0] < xs[$1] })
    let round = Array(xs[low...] + xs[..<low])
    #expect(round == round.sorted(), "left to right: \(xs)")
  }

  /// The TV's match against the computer raises by itself: a person who only throws (and
  /// the computer's turns skipped) reaches their third turn without being asked to raise
  /// or place a kubb.
  @Test func theTVsMatchRaisesByItself() throws {
    let app = try PitchSession(appVersion: "test")
    try app.startCouchSolo(name: "Mighty Maple", scene: "day", level: "club", throw: nil)
    var asked = false
    for _ in 0..<20000 {
      app.dismissHandoff()
      if (app.need?.turn ?? 0) >= 3, app.need?.cpu != true { break }
      if let k = app.need?.kind, k == "raise" || k == "punish", app.need?.cpu != true, !app.playing, app.acceptsInput {
        asked = true
      }
      if app.playing {
        try app.skipPlayback()
      } else if app.canAim, app.need?.cpu != true {
        let d = app.dial
        let back = ((d.powerLo ?? 90) + (d.powerHi ?? 90)) / 2, stop = ((d.releaseLo ?? 60) + (d.releaseHi ?? 60)) / 2
        let id = try #require(app.beginMeterInput())
        _ = try app.applyTimedThrow(back: back, stop: stop, contact: id)
        try app.finishFlight()
      } else if app.need?.kind == "throw", app.need?.cpu == true {
        try app.skipComputer()
      } else {
        try app.tick(0.05)
      }
    }
    #expect((app.need?.turn ?? 0) >= 3, "stuck at \(app.need?.kind ?? "nil")")
    #expect(!asked)
  }
}
