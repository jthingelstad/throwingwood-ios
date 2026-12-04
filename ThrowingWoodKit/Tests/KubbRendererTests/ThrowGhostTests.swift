import CoreGraphics
import Testing

@testable import KubbRenderer

@Suite struct ThrowGhostTests {
  // stripes 80...120 (middle 100), solid mark 10...30 (middle 20)
  let d = DialState(
    phase: "idle", arm: 0, crank: 0, back: 0, deadDeg: 0, overDeg: 0, powerLo: 80, powerHi: 120, releaseLo: 10,
    releaseHi: 30, lastBack: nil, lastStop: nil, crossings: nil, prompt: nil)
  let t = ThrowHud.ghostTune

  @Test func theLoopIsTheWebsTimeline() {
    #expect([t.fadeIn, t.pull, t.hold, t.after, t.rest] == [0.45, 1.1, 0.45, 1.0, 0.9])
    #expect(t.alpha == 0.6)
    // the swing from -100 to 20 at 400°/s is 0.3 s
    #expect(abs(ThrowHud.ghostLength(d) - (0.45 + 1.1 + 0.45 + 0.3 + 1.0 + 0.9)) < 1e-9)
  }

  @Test func itPullsHoldsLetsGoAndTaps() {
    let a = ThrowHud.ghostAt(0.2, d)
    #expect(a.step == .pull && !a.down && a.arm == 0 && abs(a.finger - 0.2 / 0.45) < 1e-9)
    let pulling = ThrowHud.ghostAt(0.45 + 0.55, d)
    #expect(pulling.step == .pull && pulling.down && abs(pulling.arm + 50) < 1e-9)  // eased: half way at half time
    let held = ThrowHud.ghostAt(0.45 + 1.1 + 0.2, d)
    #expect(held.step == .letGo && held.arm == -100 && held.down)
    let swinging = ThrowHud.ghostAt(2.0 + 0.1, d)
    #expect(swinging.step == .tap && abs(swinging.arm - (-100 + 40)) < 1e-6 && !swinging.down)
    let tapped = ThrowHud.ghostAt(2.3 + 0.05, d)
    #expect(tapped.step == .done && tapped.arm == 20 && tapped.down && tapped.tap > 0)
    let resting = ThrowHud.ghostAt(3.3 + 0.6, d)
    #expect(resting.finger == 0 && resting.alpha == 0)
    // and it loops
    let again = ThrowHud.ghostAt(0.2 + ThrowHud.ghostLength(d), d)
    #expect(again.step == a.step && abs(again.finger - a.finger) < 1e-9)
  }

  @Test func theSwingReachesTheSolidMarkAtTheRealSweep() {
    let swingStart = 0.45 + 1.1 + 0.45
    let s = ThrowHud.ghostAt(swingStart + 0.3 - 1e-6, d)
    #expect(s.step == .tap && abs(s.arm - 20) < 0.01)
    #expect(ThrowHud.ghostAt(swingStart + 0.3 + 1e-6, d).step == .done)
  }

  @Test func reduceMotionIsOneStillPicture() {
    for time in [0.0, 1.7, 3.1] {
      let f = ThrowHud.ghostAt(time, d, reduced: true)
      #expect(f.step == .pull && f.arm == -100 && f.back == 100 && f.down && f.finger == 1 && f.tap == 0)
      #expect(f.step.words == "PULL DOWN ↓")
    }
  }

  @Test func theWordsAreTheWebs() {
    #expect(ThrowHud.GhostStep.pull.words == "PULL DOWN ↓")
    #expect(ThrowHud.GhostStep.letGo.words == "LET GO")
    #expect(ThrowHud.GhostStep.tap.words == "TAP ON THE SOLID MARK!")
    #expect(ThrowHud.GhostStep.done.words == nil)
    #expect(ThrowHud.ghostDial(d, ThrowHud.ghostAt(2.1, d)).phase == "swinging")
    #expect(ThrowHud.ghostDial(d, ThrowHud.ghostAt(1.0, d)).phase == "winding")
  }

  @Test func theFingertipSitsBesideTheBar() {
    let size = CGSize(width: 390, height: 844)
    let p = CGPoint(x: size.width * 0.72, y: size.height * 0.55)
    let g = ThrowHud.summon(at: p, size: size, safe: ScreenInsets(top: 47, bottom: 34))
    let f = ThrowHud.ghostAt(0.1, d)
    let tip = ThrowHud.ghostFinger(g, f)
    #expect(abs(tip.x - p.x) < 0.5 && abs(tip.y - p.y) < 0.5)
    let ctx = CGContext(
      data: nil, width: 390, height: 844, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    for time in stride(from: 0.0, to: 4.3, by: 0.25) {
      ThrowHud.drawGhost(ctx, g, d, ThrowHud.ghostAt(time, d), mono: time > 2)
    }
  }
}
