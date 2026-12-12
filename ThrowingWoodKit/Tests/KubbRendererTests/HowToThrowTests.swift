import CoreGraphics
import Foundation
import Testing

@testable import KubbRenderer

/// HOW TO THROW (the web's src/ui/howto.js and tests/ui/howto.test.mjs): the four touch
/// steps word for word, each step's part of the ghost's timeline, and the bar fitted to
/// the 240 by 260 picture.
struct HowToThrowTests {
  private let box = CGSize(width: 240, height: 260)

  @Test func theWebsFourStepsAndButtons() {
    #expect(HowToThrow.steps.map(\.title) == ["Pull back", "Let go", "Tap on the solid mark", "Aim if you like"])
    #expect(HowToThrow.steps.map(\.part) == [.pull, .letGo, .tap, .all])
    #expect(HowToThrow.count(0) == "1 OF 4")
    #expect(HowToThrow.count(3) == "4 OF 4")
    #expect(HowToThrow.title == "How to throw")
  }

  @Test func theStandardBandsWithoutAMatch() {
    let d = HowToThrow.dial()
    #expect([d.powerLo, d.powerHi, d.releaseLo, d.releaseHi] == [100, 116, 52, 66])
  }

  @Test func reducedMotionShowsTheCurrentGesture() {
    let dial = HowToThrow.dial()
    func frame(_ part: HowToThrow.Part) -> ThrowHud.GhostFrame {
      ThrowHud.ghostAt(HowToThrow.stillTime(part, dial), dial)
    }
    #expect(frame(.pull).step == .pull)
    #expect(frame(.letGo).step == .letGo)
    #expect(frame(.tap).step == .tap)
    #expect(abs(frame(.tap).arm - ThrowHud.ghostRelease(dial)) < 5)
  }

  @Test func eachStepPlaysItsWindow() {
    // the web's ghostWindow at the Standard bands and a 400 degree a second sweep:
    // pulled = 0.45 + 1.1, swing = (108 + 59) / 400
    let d = HowToThrow.dial()
    let swing = 167.0 / 400
    let pull = HowToThrow.window(.pull, d, sweep: 400)
    #expect(abs(pull.lowerBound) < 1e-9 && abs(pull.upperBound - 1.65) < 1e-9)
    let letGo = HowToThrow.window(.letGo, d, sweep: 400)
    #expect(abs(letGo.lowerBound - 1.55) < 1e-9)
    #expect(abs(letGo.upperBound - (1.55 + 0.45 + swing * 0.5)) < 1e-9)
    let tap = HowToThrow.window(.tap, d, sweep: 400)
    #expect(abs(tap.lowerBound - 1.8) < 1e-9)
    #expect(abs(tap.upperBound - (2.0 + swing + 0.45)) < 1e-9)
    let all = HowToThrow.window(.all, d, sweep: 400)
    #expect(all.upperBound == ThrowHud.ghostLength(d, sweep: 400))
  }

  @Test func aStepHoldsItsLastFrameThenStartsAgain() {
    let d = HowToThrow.dial()
    let w = HowToThrow.window(.pull, d, sweep: 400)
    let span = w.upperBound - w.lowerBound
    #expect(HowToThrow.time(.pull, 0, d, sweep: 400) == w.lowerBound)
    #expect(HowToThrow.time(.pull, span + 0.3, d, sweep: 400) == w.upperBound)  // held
    #expect(abs(HowToThrow.time(.pull, span + HowToThrow.hold + 0.2, d, sweep: 400) - 0.2) < 1e-9)
    // the last step loops the whole gesture without a hold
    let all = HowToThrow.window(.all, d, sweep: 400)
    #expect(abs(HowToThrow.time(.all, all.upperBound + 0.5, d, sweep: 400) - 0.5) < 1e-9)
  }

  @Test func theBarFillsThePictureNearTheRightEdge() {
    for d in [HowToThrow.dial(), HowToThrow.dial(DialState(
      phase: "idle", arm: 0, crank: 0, back: 0, deadDeg: 0, overDeg: 0, powerLo: 90, powerHi: 130,
      releaseLo: 40, releaseHi: 80, lastBack: nil, lastStop: nil, crossings: nil, prompt: nil))]
    {
      let bar = HowToThrow.geometry(box, d)
      let ends = ThrowHud.railEnds(bar, d)
      #expect(abs(ends.top - 14) < 0.5)
      #expect(abs(ends.bottom - (box.height - 14)) < 0.5)
      #expect(abs(bar.knobX - (box.width - 62)) < 0.5)
      // the fingertip (radius 24) stays inside the picture
      let finger = bar.knobX + HowToThrow.fingerBeside
      #expect(finger + 24 <= box.width)
    }
  }

  @Test func theWordsGoTowardTheMiddle() {
    let d = HowToThrow.dial()
    let bar = HowToThrow.geometry(box, d)
    for words in ["PULL DOWN ↓", "LET GO", "TAP ON THE SOLID MARK!"] {
      let w = ThrowHud.wordsLayout(
        bar, d, lines: [words], width: box.width, measure: { text, size in CGFloat(text.count) * size * 0.5 })
      #expect(w?.right == true, "\(words) ends left of the bar")
      #expect((w?.points.first?.x ?? 0) < bar.knobX)
    }
  }
}
