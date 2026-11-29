import Foundation
import KubbEngine
import Testing

@testable import KubbPitch

/// Actions made as an honest client makes them, for the tests of a match the engine checks
/// (engine 1.5.0, `applyFrom` with the live check): a scripted launch is not one the dial
/// makes, and the computer's throw must be exactly the engine's own.

/// The engine of `minor` at `snapshot`, with `control` (`setControl`).
func reference(_ snapshot: String, minor: String, control: String) throws -> Engine {
  let e = try Engine(minor: minor, appVersion: "0.0-test")
  _ = try e.call("restore", json: snapshot)
  _ = try e.call("setControl", json: control)
  return e
}

/// The next throw as the engine makes it from `snapshot`: the computer's own throw when the
/// computer throws (its think and swing played out frame by frame, as the host's board
/// plays them), else a person's swing on the dial to the middle of the power band and of
/// the release band (what a finger does, `DriveTests.swing`). Nil when no throw is next.
func honestThrow(_ snapshot: String, minor: String = Engine.newest) throws -> JSONText? {
  let probe = try reference(snapshot, minor: minor, control: #"{"sides":[],"cpu":false}"#)
  let need = try JSONNode.parse(probe.call("need"))
  guard need["kind"]?.string == "throw", let side = need["side"]?.string else { return nil }
  if need["cpu"]?.bool == true {
    let e = try reference(snapshot, minor: minor, control: #"{"sides":[],"cpu":true}"#)
    for _ in 0..<6000 {
      let out = try JSONNode.parse(e.call("frame", json: #"{"dt":0.05,"plan":false}"#))
      if let a = out["action"] { return a.raw }
    }
    return nil
  }
  let e = try reference(snapshot, minor: minor, control: #"{"sides":["\#(side)"],"cpu":false}"#)
  // a baton aimed at the far corner's base kubb, well clear of the king: with engine 1.7's
  // pieces the default aim at the field kubbs round the king topples it within the first
  // turn, and the tests need a match that goes on (a dial throw is honest at any target)
  if need["setup"]?["projectile"]?.string == "baton", need["setup"]?["kingShot"]?.bool != true {
    _ = try? e.call("setTarget", json: #"{"x":2,"y":8,"snap":true}"#)
  }
  return try swing(e)
}

/// A person's swing on engine `e` (set up for the throw, or a baton to go): the dial's
/// bands read from its first frame, back to the power band's middle, a fast flick to the
/// release band's middle, then the finger lifts. The action the release makes, or the
/// frame's whole answer when it holds the baton (a blind throw to go) and `whole` is set.
func swing(_ e: Engine, whole: Bool = false) throws -> JSONText? {
  let dt = 1.0 / 60
  var last: JSONNode?
  func arm(_ deg: Double?) throws -> JSONNode {
    let input = deg.map { #"{"dt":\#(dt),"arm":\#($0)}"# } ?? #"{"dt":\#(dt)}"#
    let out = try JSONNode.parse(e.call("frame", json: input))
    last = out
    return out
  }
  let first = try arm(0)
  let dial = first["dial"]
  let back = ((dial?["powerLo"]?.double ?? 120) + (dial?["powerHi"]?.double ?? 150)) / 2
  let stop = ((dial?["releaseLo"]?.double ?? 32) + (dial?["releaseHi"]?.double ?? 48)) / 2
  var a = -5.0
  _ = try arm(a)
  while a > -back {
    a = max(-back, a - 400 * dt)
    _ = try arm(a)
  }
  while a < stop {
    a = min(stop, a + 2400 * dt)
    let out = try arm(a)
    if let act = out["action"] { return act.raw }
    if whole, out["held"] != nil { return out.raw }
  }
  for _ in 0..<4 {
    let out = try arm(nil)
    if let act = out["action"] { return act.raw }
    if whole, out["held"] != nil { return out.raw }
  }
  return whole ? last?.raw : nil
}

/// The next throw from controller `p`'s state now, made honestly.
@MainActor func honestThrow(_ p: PitchController) throws -> JSONText? {
  try honestThrow(p.engine.call("snapshot"), minor: p.engine.minor)
}
