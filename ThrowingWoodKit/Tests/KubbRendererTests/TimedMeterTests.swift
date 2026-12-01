import CoreGraphics
import KubbPitch
import Testing

@testable import KubbRenderer

@MainActor struct TimedMeterTests {
  private let bounds = CGRect(x: 0, y: 0, width: 390, height: 844)
  private let epoch = 32.0
  private let sampleRate = 240.0

  private func layout(_ kind: MeterKind) -> MeterLayout {
    MeterLayout.make(kind: kind, side: .right, bounds: bounds, safeTop: 47, safeBottom: 34)
  }

  private func sample(_ arm: Double, at index: Int, on layout: MeterLayout) throws
    -> MeterInput.Sample
  {
    let p: CGPoint
    if let clock = layout.clock {
      p = clock.point(arm: arm, radius: clock.radius * 1.6)
    } else {
      let linear = try #require(layout.linear)
      // Grab the knob below home, keeping the same finger offset throughout.
      p = CGPoint(x: linear.knobX, y: linear.y(arm: arm) + 12)
    }
    return MeterInput.Sample(point: p, time: epoch + Double(index) / sampleRate)
  }

  private func bands(_ dial: DialState) throws -> (back: Double, stop: Double) {
    let back = (try #require(dial.powerLo) + #require(dial.powerHi)) / 2
    let stop = (try #require(dial.releaseLo) + #require(dial.releaseHi)) / 2
    return (back, stop)
  }

  private func stroke(back: Double, stop: Double, end: Int = 120) -> [Double] {
    // Draw back over 300 ms, pause for 100 ms, then flick forward.
    (0...end).map { i in
      if i <= 72 { return -back * Double(i) / 72 }
      if i <= 96 { return -back }
      return -back + (back + stop) * Double(i - 96) / Double(end - 96)
    }
  }

  private func start(_ pitch: PracticePitch, on layout: MeterLayout, at index: Int = 0)
    throws -> (MeterInput, UInt64)
  {
    let press = try sample(0, at: index, on: layout)
    let contact = try #require(pitch.beginMeterInput())
    var input = MeterInput(layout: layout, grab: layout.linear == nil ? 0 : 12, start: press)
    let released = try pitch.applyMeterFrames(input.begin(), contact: contact)
    #expect(!released)
    return (input, contact)
  }

  private func action(_ pitch: PracticePitch) throws -> JSONText {
    try pitch.finishFlight()
    try pitch.finishFlight()
    #expect(pitch.trail.actions.count == 1)
    let action = try #require(pitch.trail.actions.first)
    #expect(try JSONNode.parse(action.text)["type"]?.string == "throw")
    return action
  }

  private func deliver(_ kind: MeterKind, displayHz: Int, batchSize: Int, end: Int = 143) throws
    -> JSONText
  {
    let pitch = try PracticePitch(appVersion: "test")
    let d = try bands(pitch.dial)
    // Lift in between the resampler's ticks, at the release band's middle.
    let arms = stroke(back: d.back, stop: d.stop, end: end)
    let layout = layout(kind)
    let (seed, contact) = try start(pitch, on: layout)
    var input = seed
    let displayStride = Int(sampleRate) / displayHz
    var frames: [MeterInput.Frame] = []
    for i in arms.indices.dropFirst() {
      let p = try sample(arms[i], at: i, on: layout)
      if i == arms.count - 1 {
        frames += input.finish(at: p)
      } else {
        frames += input.append(p)
      }
      if i.isMultiple(of: batchSize) || i == arms.count - 1 {
        let released = try pitch.applyMeterFrames(frames, contact: contact)
        #expect(released == (i == arms.count - 1))
        frames.removeAll(keepingCapacity: true)
      }
      if i.isMultiple(of: displayStride) {
        try pitch.tick(1 / Double(displayHz))
      }
    }
    #expect(!pitch.isMeterContact(contact))
    #expect(pitch.playing)
    let action = try action(pitch)
    let stop = try #require(JSONNode.parse(action.text)["swing"]?["stop"]?.double)
    #expect(abs(stop - d.stop) < 1e-8)
    return action
  }

  @Test func aTimedStrokeKeepsItsActionAcrossDisplayCadencesAndBatchSizes() throws {
    for kind in [MeterKind.clock, .linear] {
      let reference = try deliver(kind, displayHz: 60, batchSize: 1)
      for (hz, batch) in [(30, 8), (60, 4), (120, 2), (120, 11)] {
        let action = try deliver(kind, displayHz: hz, batchSize: batch)
        #expect(action == reference, "\(kind), \(hz) Hz, batches of \(batch)")
      }
    }
  }

  @Test func theClockAndLinearMeterMeasureTheSameTimedSwing() throws {
    let clock = try JSONNode.parse(deliver(.clock, displayHz: 120, batchSize: 1).text)
    let linear = try JSONNode.parse(deliver(.linear, displayHz: 30, batchSize: 8).text)
    for field in ["back", "stop"] {
      let c = try #require(clock["swing"]?[field]?.double)
      let l = try #require(linear["swing"]?[field]?.double)
      #expect(abs(c - l) < 1e-8, "\(field)")
    }
    for field in ["powerV", "releaseV", "steady"] {
      let c = try #require(clock["verdicts"]?[field]?.raw)
      let l = try #require(linear["verdicts"]?[field]?.raw)
      #expect(c == l, "\(field)")
    }
    let c = try #require(clock["launch"]?["speed"]?.double)
    let l = try #require(linear["launch"]?["speed"]?.double)
    #expect(abs(c - l) < 1e-8)
  }

  @Test func theSamePathTakenFasterProducesAFasterLaunch() throws {
    let fast = try JSONNode.parse(deliver(.linear, displayHz: 60, batchSize: 4, end: 119).text)
    let slow = try JSONNode.parse(deliver(.linear, displayHz: 60, batchSize: 4, end: 159).text)
    let fastSpeed = try #require(fast["launch"]?["speed"]?.double)
    let slowSpeed = try #require(slow["launch"]?["speed"]?.double)
    #expect(fastSpeed > slowSpeed)
  }

  @Test func cancellationPastHomeDiscardsTheOldContactAndTheNextSwingCommitsOnce() throws {
    let pitch = try PracticePitch(appVersion: "test")
    let layout = layout(.clock)
    let d = try bands(pitch.dial)
    let arms = stroke(back: d.back, stop: d.stop)
    let (seed, contact) = try start(pitch, on: layout)
    var input = seed
    for i in arms.indices.dropFirst().dropLast(2) {
      let released = try pitch.applyMeterFrames(
        input.append(sample(arms[i], at: i, on: layout)), contact: contact)
      #expect(!released)
    }
    #expect(pitch.dial.phase == "swinging" && pitch.dial.arm > 0)
    try pitch.cancelInput()
    #expect(pitch.dial.phase == "idle" && !pitch.playing)
    #expect(!pitch.isMeterContact(contact))
    #expect(pitch.trail.actions.isEmpty)

    let (nextSeed, nextContact) = try start(pitch, on: layout, at: 240)
    var nextInput = nextSeed
    let staleLift = try input.finish(at: sample(d.stop, at: 120, on: layout))
    #expect(try !pitch.applyMeterFrames(staleLift, contact: contact))
    #expect(pitch.isMeterContact(nextContact))
    for i in arms.indices.dropFirst().dropLast() {
      let p = try sample(arms[i], at: 240 + i, on: layout)
      let released = try pitch.applyMeterFrames(nextInput.append(p), contact: nextContact)
      #expect(!released)
    }
    let lift = try nextInput.finish(at: sample(d.stop, at: 360, on: layout))
    #expect(try pitch.applyMeterFrames(lift, contact: nextContact))
    #expect(try !pitch.applyMeterFrames(lift, contact: nextContact))
    _ = try action(pitch)
  }

  @Test func aBackswingHoldAndAShortLiftLeaveTheDialReady() throws {
    let pitch = try PracticePitch(appVersion: "test")
    let layout = layout(.linear)
    let d = try bands(pitch.dial)
    let (seed, contact) = try start(pitch, on: layout)
    var input = seed
    let arms = stroke(back: d.back, stop: d.stop)
    for i in 1...72 {
      let p = try sample(arms[i], at: i, on: layout)
      #expect(try !pitch.applyMeterFrames(input.append(p), contact: contact))
    }
    #expect(try !pitch.applyMeterFrames(input.hold(until: epoch + 0.5), contact: contact))
    #expect(pitch.dial.phase == "winding")
    #expect(abs(pitch.dial.back - d.back) < 1e-8)

    // Bring a forward swing almost to home and lift while it is still behind the player.
    for i in 1...12 {
      let p = try sample(-d.back + (d.back - 3) * Double(i) / 12, at: 120 + i, on: layout)
      #expect(try !pitch.applyMeterFrames(input.append(p), contact: contact))
    }
    #expect(pitch.dial.phase == "swinging" && pitch.dial.arm < 0)
    let shortLift = try input.finish(at: sample(-3, at: 134, on: layout))
    #expect(try !pitch.applyMeterFrames(shortLift, contact: contact))
    #expect(pitch.dial.phase == "idle" && !pitch.playing && pitch.trail.actions.isEmpty)
    #expect(!pitch.isMeterContact(contact))
  }

  @Test func aHeldForwardStopCommitsOnceEvenWhenTheFingerThenLifts() throws {
    let pitch = try PracticePitch(appVersion: "test")
    let layout = layout(.clock)
    let d = try bands(pitch.dial)
    let (seed, contact) = try start(pitch, on: layout)
    var input = seed
    let arms = stroke(back: d.back, stop: d.stop)
    for i in arms.indices.dropFirst() {
      let p = try sample(arms[i], at: i, on: layout)
      #expect(try !pitch.applyMeterFrames(input.append(p), contact: contact))
    }
    #expect(pitch.dial.phase == "swinging" && pitch.dial.arm > 0)
    let held = input.hold(until: epoch + 0.575)
    #expect(try pitch.applyMeterFrames(held, contact: contact))
    let lift = try input.finish(at: sample(d.stop, at: 146, on: layout))
    #expect(try !pitch.applyMeterFrames(lift, contact: contact))
    _ = try action(pitch)
  }
}
