import Foundation
import KubbPitch
import Testing

@testable import KubbRenderer

/// The timed throw (TimedThrow.swift), the web's src/game/timed.js: pull, let go, tap.
@MainActor struct TimedThrowTests {
  private let unit = 390.0

  /// A stroke pulled to `back` degrees and let go at `swingAt`.
  private func swinging(back: Double, at swingAt: Double = 10) -> TimedThrow {
    var s = TimedThrow(y: 500, time: swingAt - 0.5, unit: unit)
    s.track(y: 500 + back / TimedThrow.tune.pullPerUnit * unit)
    let started = s.start(at: swingAt)
    #expect(started)
    return s
  }

  @Test func thePullFollowsTheFingerAndIsCapped() {
    var s = TimedThrow(y: 500, time: 0, unit: unit)
    #expect(s.phase == .pull && s.back == 0)
    s.track(y: 500 + unit / 4)
    #expect(abs(s.back - 100) < 1e-9)
    s.track(y: 500 + unit / 8)  // easing back is allowed
    #expect(abs(s.back - 50) < 1e-9)
    s.track(y: 400)  // above the press winds nothing
    #expect(s.back == 0)
    s.track(y: 500 + unit * 2)
    #expect(s.back == TimedThrow.tune.maxBack)
    #expect(s.arm(at: 5) == -TimedThrow.tune.maxBack)
  }

  @Test func aShortPullIsLetDownAndAPullLetGoBeforeTheSwingThrowsNothing() {
    var s = TimedThrow(y: 0, time: 0, unit: unit)
    s.track(y: (TimedThrow.tune.minBack - 1) / TimedThrow.tune.pullPerUnit * unit)
    let started = s.start(at: 1)
    #expect(!started)
    #expect(s.phase == .pull)
    #expect(s.release(at: 1.2) == .pull)
  }

  @Test func theSweepIsOneTempoAndTheTapIsJudgedOnItsOwnTime() {
    let s = swinging(back: 100)
    #expect(s.sweep == 400)
    #expect(abs(s.arm(at: 10.25) - 0) < 1e-9)
    #expect(abs(s.arm(at: 10.5) - 100) < 1e-9)
    guard case .thrown(let back, let stop) = s.release(at: 10.5) else {
      Issue.record("no throw")
      return
    }
    #expect(back == 100 && abs(stop - 100) < 1e-9)
    // 10 ms late is 4 degrees on: the time, never a frame, decides it
    guard case .thrown(_, let later) = s.release(at: 10.51) else { return }
    #expect(abs(later - 104) < 1e-9)
    #expect(abs((s.offMs(stop: later, releaseLo: 90, releaseHi: 110) ?? 0) - 10) < 1e-9)
    #expect(s.offMs(stop: later, releaseLo: nil, releaseHi: 110) == nil)
  }

  @Test func tooEarlyAndTooLate() {
    let s = swinging(back: 100)
    #expect(s.release(at: 10.2) == .early)  // still behind six o'clock
    let late = 10 + (100 + TimedThrow.tune.cap + 1) / 400
    #expect(s.late(at: late))
    #expect(s.release(at: late) == .late)
    #expect(!s.late(at: 10.5))
  }

  @Test func theSamplesAreTheWebsFlick() {
    let samples = TimedThrow.samples(back: 120, stop: 90)
    #expect(samples.first == .init(phase: .down, x: 0, y: 0, t: 0))
    #expect(samples[1] == .init(phase: .move, x: 0, y: 0.2, t: 0.3))
    #expect(samples[2] == .init(phase: .move, x: 0, y: 0.2, t: 0.4))
    // 210 degrees at 1300 a second, 120 samples a second: 20 steps
    #expect(samples.count == 3 + 20)
    let last = samples[samples.count - 1]
    #expect(last.phase == .up)
    #expect(abs(last.y - -0.15) < 1e-12)
    #expect(abs(last.t - (0.4 + 210.0 / 1300)) < 1e-12)
    #expect(samples.dropFirst(3).dropLast().allSatisfy { $0.phase == .move })
  }

  private func bands(_ dial: DialState) throws -> (back: Double, stop: Double) {
    let back = (try #require(dial.powerLo) + #require(dial.powerHi)) / 2
    let stop = (try #require(dial.releaseLo) + #require(dial.releaseHi)) / 2
    return (back, stop)
  }

  @Test func aTapOnTheReleaseBarThrowsOnceAtThatAngle() throws {
    let pitch = try PracticePitch(appVersion: "test")
    let d = try bands(pitch.dial)
    let contact = try #require(pitch.beginMeterInput())
    let s = swinging(back: d.back)
    guard case .thrown(let back, let stop) = s.release(at: 10 + (d.back + d.stop) / 400) else {
      Issue.record("no throw")
      return
    }
    #expect(try pitch.applyTimedThrow(back: back, stop: stop, contact: contact))
    #expect(!pitch.isMeterContact(contact))
    #expect(try !pitch.applyTimedThrow(back: back, stop: stop, contact: contact))
    try pitch.finishFlight()
    try pitch.finishFlight()
    #expect(pitch.trail.actions.count == 1)
    let action = try JSONNode.parse(try #require(pitch.trail.actions.first).text)
    #expect(action["type"]?.string == "throw")
    #expect(action["input"]?.string == "touch")
    let thrownStop = try #require(action["swing"]?["stop"]?.double)
    let thrownBack = try #require(action["swing"]?["back"]?.double)
    // the engine reads the flick a tick at a time: the angle within a tick's travel
    #expect(abs(thrownStop - d.stop) < 1300.0 / 120)
    #expect(abs(thrownBack - d.back) < 1)
  }

  @Test func aCancelledContactCannotThrow() throws {
    let pitch = try PracticePitch(appVersion: "test")
    let d = try bands(pitch.dial)
    let contact = try #require(pitch.beginMeterInput())
    try pitch.cancelInput()
    #expect(try !pitch.applyTimedThrow(back: d.back, stop: d.stop, contact: contact))
    #expect(!pitch.playing && pitch.trail.actions.isEmpty)
    let next = try #require(pitch.beginMeterInput())
    #expect(try pitch.applyTimedThrow(back: d.back, stop: d.stop, contact: next))
  }
}
