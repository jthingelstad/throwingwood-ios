import CoreGraphics
import Testing

@testable import KubbRenderer

@Suite struct ThrowHudTests {
  let phone = CGSize(width: 390, height: 844)
  let safe = ScreenInsets(top: 47, bottom: 34)
  let wide = CGSize(width: 844, height: 390)
  let wideSafe = ScreenInsets(top: 0, left: 47, bottom: 21, right: 47)

  @Test func theBarIsSummonedWithItsHomeUnderThePress() {
    let p = CGPoint(x: 300, y: 500)
    let g = ThrowHud.summon(at: p, size: phone, safe: safe)
    #expect(abs(g.knobX - p.x) < 0.5)
    #expect(abs(g.yHome - p.y) < 0.5)
    #expect(g.side == .right)
    // a press at the left half: the words go toward the middle, to the right
    let l = ThrowHud.summon(at: CGPoint(x: 80, y: 500), size: phone, safe: safe)
    #expect(l.side == .left)
    #expect(!ThrowHud.wordsPlace(l, dial()).right)
    #expect(ThrowHud.wordsPlace(g, dial()).right)
  }

  @Test func theBarStaysOnTheScreen() {
    for (size, s) in [(phone, safe), (wide, wideSafe)] {
      for p in [CGPoint(x: 2, y: 2), CGPoint(x: size.width - 2, y: size.height - 2), CGPoint(x: size.width / 2, y: 10)] {
        let g = ThrowHud.summon(at: p, size: size, safe: s)
        #expect(g.box.minX >= s.left + ThrowHud.tune.pad - 0.5)
        #expect(g.box.maxX <= size.width - s.right - ThrowHud.tune.pad + 0.5)
        #expect(g.box.minY >= s.top + ThrowHud.tune.pad - 0.5)
        #expect(g.box.maxY <= size.height - s.bottom - ThrowHud.tune.pad + 0.5)
        #expect(g.travel > 100)
      }
    }
  }

  @Test func thePullDrawsTheKnobDownUnderTheFinger() {
    // the pull's distance and the bar's scale are separate: what matters is that a pull
    // down moves the knob down and the release band is above home
    let g = ThrowHud.summon(at: CGPoint(x: 300, y: 500), size: phone, safe: safe)
    #expect(g.y(arm: -60) > g.yHome)
    #expect(g.y(arm: 30) < g.yHome)
    let ends = ThrowHud.railEnds(g, dial())
    #expect(ends.top < g.y(arm: 40))
    #expect(ends.bottom > g.y(arm: -120))
  }

  @Test func itHoldsTheTapThenFades() {
    #expect(ThrowHud.fade(since: 0) == 1)
    #expect(ThrowHud.fade(since: 1.19) == 1)
    #expect(abs(ThrowHud.fade(since: 1.4) - 0.5) < 0.01)
    #expect(ThrowHud.fade(since: 1.6) == 0)
    #expect(ThrowHud.fade(since: 9) == 0)
  }

  @Test func itDrawsInEveryScene() {
    let ctx = CGContext(
      data: nil, width: 390, height: 844, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let g = ThrowHud.summon(at: CGPoint(x: 300, y: 500), size: phone, safe: safe)
    ThrowHud.draw(ctx, g, dial(), alpha: 1, mono: false)
    ThrowHud.draw(ctx, g, dial(phase: "swinging", arm: 20, back: 100), alpha: 0.5, mono: true)
  }

  @Test func standHasNoPlate() {
    #expect(TrayPlate.column == [.arc, .tilt])
    let frames = TrayFrames(
      column: CGRect(origin: CGPoint(x: 10, y: 600), size: Tray.column(wide: false)), edge: .left, ceiling: 200,
      wide: false, sideWidth: 200)
    #expect(frames.stack().keys.sorted { $0.rawValue < $1.rawValue } == [.arc, .tilt])
    #expect(Tray.column(wide: false).height == Tray.phonePlate.height * 2 + Tray.gap)
  }

  func dial(phase: String = "winding", arm: Double = -40, back: Double = 40) -> DialState {
    DialState(
      phase: phase, arm: arm, crank: arm, back: back, deadDeg: 0, overDeg: 0, powerLo: 80, powerHi: 120,
      releaseLo: 10, releaseHi: 25, lastBack: nil, lastStop: nil, crossings: nil, prompt: "PULL DOWN ↓")
  }
}
