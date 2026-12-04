import Foundation

// The throw's nudge (Jamie, 2026-11-19: "A couple of users have had a lot of
// confusion on how to throw. It would be awesome if we see the user not making
// progress on a throw to animate a nudge in the screen on what to do. Have the
// UI show it not a separate how to page."). When a player is stuck on their own
// throw, the timed throw's ghost (ThrowGhost.swift, the web's ghostAt) shows one
// throw beside the summon spot. This file decides when: `NudgeTrigger`, the web's
// src/game/nudge.js, same numbers. `NudgeSwing` is the swing the layouts keep room
// for (`LinearMeter.nudgeSweep`).
//
// Pure: no UIKit, no engine. Drawing only: never fed to the engine, sent or recorded.

public struct NudgeTune: Sendable, Equatable {
  // when it starts
  public var learnedAt = 3  // throws ever made on this device before it counts as learned
  public var learnCap = 9  // the counter kept on the device stops here
  public var wait = 8.0  // s in the aim without touching the meter before a new device is nudged
  public var idle = 30.0  // s with no input of any kind before a learned device is nudged
  public var fumbles = 2  // presses on the meter in a row that made no throw
  public var fumbleDelay = 0.8  // s after the last of those before the nudge starts
  public var fadeOut = 0.15  // s the ghost takes to fade when it stops
  // the swing the layout keeps room for (NudgeSwing) where the dial has no bands yet
  public var defaultBack = 120.0
  public var defaultRelease = 90.0
  public init() {}
}

public struct NudgeSwing: Equatable, Sendable {
  public let back, release: Double
  /// To the middle of the power band, forward to the middle of the release band.
  public init(_ d: DialState, tune: NudgeTune = NudgeTune()) {
    func mid(_ lo: Double?, _ hi: Double?) -> Double? {
      guard let lo, let hi, hi > lo else { return nil }
      return (lo + hi) / 2
    }
    back = mid(d.powerLo, d.powerHi) ?? tune.defaultBack
    release = mid(d.releaseLo, d.releaseHi) ?? tune.defaultRelease
  }
  public init(back: Double, release: Double) {
    self.back = back
    self.release = release
  }
}

/// When the nudge shows. Its waits count only eligible time: this player's own
/// throw to make, nothing over the pitch, no finger down, the dial idle.
///
/// A device with fewer than `learnedAt` throws is nudged after `wait` s in the
/// aim without a press on the meter (taps that move the circle do not count). A
/// learned one after `fumbles` presses on the meter in a row that made no throw
/// (`fumbleDelay` after the last), or after `idle` s with no input. Two fumbles
/// bring it on a new device too. A throw clears the fumbles.
public struct NudgeTrigger: Sendable {
  public var tune: NudgeTune
  public private(set) var thrown: Int
  public private(set) var fumbles = 0
  public private(set) var showing = false
  private var clock = 0.0, meterAt = 0.0, inputAt = 0.0
  private var endedAt = -Double.infinity
  private var shownAt = 0.0, fade = 0.0, lastT = 0.0

  public init(thrown: Int = 0, tune: NudgeTune = NudgeTune()) {
    self.tune = tune
    self.thrown = min(tune.learnCap, max(0, thrown))
  }

  public var learned: Bool { thrown >= tune.learnedAt }

  /// A throw is wanted (a new aim).
  public mutating func aimBegan() {
    meterAt = clock
    inputAt = clock
  }
  /// Any input: a press anywhere, a plan button.
  public mutating func input() { inputAt = clock }
  /// A press on the meter, beside the ring, or a stroke in the throw zone.
  public mutating func meterPressed() {
    input()
    meterAt = clock
    showing = false
  }
  /// A press on the meter ended, with a throw or without.
  public mutating func pressEnded(thrown: Bool) {
    input()
    meterAt = clock
    showing = false
    if thrown {
      fumbles = 0
      endedAt = -.infinity
      self.thrown = min(tune.learnCap, self.thrown + 1)
    } else {
      fumbles += 1
      endedAt = clock
    }
  }

  var wanted: Bool {
    if fumbles >= tune.fumbles && clock - endedAt >= tune.fumbleDelay { return true }
    if !learned { return clock - meterAt >= tune.wait }
    return clock - inputAt >= tune.idle
  }

  /// Eligible seconds until it would start, if nothing else happens (for a host
  /// that sleeps its display link meanwhile). 0 while showing.
  public var untilWanted: Double {
    if showing { return 0 }
    var due = learned ? inputAt + tune.idle : meterAt + tune.wait
    if fumbles >= tune.fumbles { due = min(due, endedAt + tune.fumbleDelay) }
    return max(0, due - clock)
  }

  /// Time passing. Returns whether to draw, the timeline's time and the fade.
  public mutating func step(_ dt: Double, eligible: Bool) -> (show: Bool, t: Double, alpha: Double) {
    if !eligible {
      showing = false
    } else {
      clock += dt
      if !showing && wanted {
        showing = true
        shownAt = clock
      }
    }
    if showing {
      fade = 1
      lastT = clock - shownAt
    } else {
      fade = max(0, fade - dt / tune.fadeOut)
    }
    return (fade > 0, lastT, fade)
  }
}
