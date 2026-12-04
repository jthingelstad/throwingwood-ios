import Foundation
import Testing

@testable import KubbRenderer

/// The nudge: when it starts and stops, and the ghost's throw (the web's numbers).
struct NudgeTests {
  private func run(_ n: inout NudgeTrigger, _ seconds: Double, eligible: Bool = true) -> Bool {
    var shown = false
    for _ in 0..<Int((seconds * 60).rounded()) { shown = n.step(1.0 / 60, eligible: eligible).show }
    return shown
  }

  @Test func newDeviceAfterEightSecondsWithoutTheMeter() {
    var n = NudgeTrigger(thrown: 0)
    n.aimBegan()
    #expect(!run(&n, 7.9))
    #expect(run(&n, 0.2))
    // a press on the meter stops it at once and starts the wait again
    n.meterPressed()
    #expect(!n.showing)
    #expect(abs(n.untilWanted - 8) < 1e-9)
  }

  @Test func tapsThatAimDoNotCount() {
    var n = NudgeTrigger(thrown: 1)
    n.aimBegan()
    _ = run(&n, 5)
    n.input()  // a tap that moved the circle: the meter's wait goes on
    #expect(!run(&n, 2.9))
    #expect(run(&n, 0.2))
  }

  @Test func learnedDeviceAfterThirtySecondsIdleOrTwoFumbles() {
    var n = NudgeTrigger(thrown: 3)
    #expect(n.learned)
    n.aimBegan()
    #expect(!run(&n, 29.9))
    #expect(run(&n, 0.2))
    n.meterPressed()
    n.pressEnded(thrown: false)
    #expect(!run(&n, 5))
    n.meterPressed()
    n.pressEnded(thrown: false)
    #expect(!run(&n, 0.75))
    #expect(run(&n, 0.1))
    // a throw clears the fumbles and counts, up to the cap
    n.pressEnded(thrown: true)
    #expect(n.fumbles == 0 && n.thrown == 4)
    for _ in 0..<10 { n.pressEnded(thrown: true) }
    #expect(n.thrown == 9)
  }

  @Test func onlyEligibleTimeCounts() {
    var n = NudgeTrigger(thrown: 0)
    n.aimBegan()
    _ = run(&n, 6)
    #expect(!run(&n, 60, eligible: false))  // the computer's turn, a finger down, the plan
    #expect(!run(&n, 1.9))
    #expect(run(&n, 0.2))
    // it fades out over 0.15 s when it stops
    let fade = n.step(0.05, eligible: false)
    #expect(fade.show && abs(fade.alpha - (1 - 0.05 / 0.15)) < 1e-9)
    #expect(!n.step(0.11, eligible: false).show)
  }

  @MainActor @Test func swingIsTheMiddlesOfTheBands() throws {
    let pitch = try PracticePitch(appVersion: "test")
    let d = pitch.dial
    let s = NudgeSwing(d)
    let lo = try #require(d.powerLo), hi = try #require(d.powerHi)
    #expect(s.back == (lo + hi) / 2)
    #expect(s.release == ((d.releaseLo ?? 0) + (d.releaseHi ?? 0)) / 2)
  }
}
