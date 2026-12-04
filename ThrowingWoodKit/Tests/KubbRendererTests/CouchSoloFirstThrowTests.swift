import CoreGraphics
import Foundation
import Testing

@testable import KubbRenderer

/// The TV's match against the computer takes the remote's first throw (2026-12-04: the
/// match sat on "Turn 1 · baton 1 of 1", its throw to go, and no swipe threw).
@MainActor struct CouchSoloFirstThrowTests {
  /// A solo match on the TV, set out as TVPlay sets it (the hand-off a cue, the player's
  /// side view at the TV's size), accepts its first throw from the remote's pad, read through
  /// GameController: a swipe down, the lift, the click in the band.
  @Test func aCouchSoloTakesTheFirstThrowFromThePad() throws {
    let s = try PitchSession(appVersion: "test")
    s.handoffCues = true
    try s.startCouchSolo(name: "Mighty Maple", scene: "day", level: "club", throw: nil)
    let size = CGSize(width: 1920, height: 1080)
    let safe = ScreenInsets(top: 60, left: 80, bottom: 60, right: 80)
    for _ in 0..<60 {
      s.sideView(size: size, safe: safe)
      try s.tick(1.0 / 60)
    }
    #expect(s.need?.kind == "togo", "the match opens on the throw to go")
    #expect(s.canAim && s.handoff == nil, "and it is the player's to throw")

    // the finger lands, swipes down two thirds of the pad, and lifts
    var pad = PadTouch()
    var pull = RemotePull()
    var t = 10.0
    func feed(_ e: PadTouch.Event?) {
      switch e {
      case .began(let y)?: pull.began(y: y, at: t)
      case .moved(let y)?, .ended(let y)?: pull.moved(y: y, at: t)
      case nil: break
      }
    }
    feed(pad.dpad(x: 0, y: 0.6, touched: true))
    for i in 1...10 {
      t += 0.02
      feed(pad.dpad(x: 0, y: 0.6 - Double(i) * 0.14, touched: true))
    }
    t += 0.02
    feed(pad.touched(false))
    let lifted = pull.lifted()
    var stroke = try #require(lifted, "the swipe is a pull")
    #expect(stroke.back > 100)
    let started = stroke.start(at: t)
    #expect(started)
    let d = s.dial
    let mid = ((d.releaseLo ?? 60) + (d.releaseHi ?? 60)) / 2
    guard case .thrown(let back, let stop) = stroke.release(at: t + (mid + stroke.back) / stroke.sweep) else {
      Issue.record("the click in the band throws")
      return
    }
    let id = try #require(s.beginMeterInput())
    #expect(try s.applyTimedThrow(back: back, stop: stop, contact: id))
    #expect(s.playing, "the baton is in the air")
  }

  @Test func thePadsTouchIsAFingerDownMovingAndLifted() {
    var pad = PadTouch()
    // a remote with a touch report: the touch begins where the finger lands
    #expect(pad.dpad(x: 0.1, y: 0.5, touched: true) == .began(y: PadTouch.y(0.5)))
    #expect(pad.dpad(x: 0.1, y: 0.2, touched: true) == .moved(y: PadTouch.y(0.2)))
    #expect(pad.touched(false) == .ended(y: PadTouch.y(0.2)))
    #expect(pad.dpad(x: 0, y: 0, touched: false) == nil, "the rest after the lift is no touch")
    // a remote with none: off (0, 0) is a finger, back to it the lift where the finger was
    #expect(pad.dpad(x: 0, y: 0.4, touched: nil) == .began(y: PadTouch.y(0.4)))
    #expect(pad.dpad(x: 0, y: -0.3, touched: nil) == .moved(y: PadTouch.y(-0.3)))
    #expect(pad.dpad(x: 0, y: 0, touched: nil) == .ended(y: PadTouch.y(-0.3)))
    // down the pad is down the screen, and two thirds of the pad is the whole pull
    #expect(PadTouch.y(-1) > PadTouch.y(1))
    #expect(abs(PadTouch.y(-1.0 / 3) - PadTouch.y(1) - CouchTune.remoteFull) < 1e-9)
  }
}
