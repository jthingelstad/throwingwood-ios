import KubbRenderer
import SwiftUI

/// The window and throwing line are two presentations of the same game.
@MainActor @Observable final class VisionMatch {
  var solo: PitchSession?
  let online = VisionOnline()
  var pitch: PitchSession? { online.finished ?? online.connection?.board ?? solo }
  let tabletop = SpatialPitch()
  let tableWood = DirectWood()
  let lineWood = DirectWood()
  let tableGuide = DirectFlightGuide()
  let lineGuide = DirectFlightGuide()
  var lineBoard: SpatialPitch?
  var replay: SpatialShotReplay?
  var replayFromTabletop = false
  var atLine = false
  var switching = false
  var revision = 0
  var strength = 0.65
  var throwHint = ""
  private var contact: UInt64?
  private weak var thrower: PitchSession?
  var currentDraw: UInt64? {
    guard let pitch, pitch === thrower, let contact, pitch.isMeterContact(contact) else { return nil }
    return contact
  }

  func beginDraw() -> Bool {
    guard contact == nil, let pitch, let id = pitch.beginMeterInput() else { return false }
    thrower = pitch
    contact = id
    throwHint = ""
    return true
  }

  func cancel() {
    if let contact, let thrower, thrower.isMeterContact(contact) { try? thrower.cancelInput() }
    thrower = nil
    contact = nil
  }

  /// The assisted control winds using the chosen strength. A single lift
  /// drives the same touch pendulum used for multiplayer and solo play.
  func release(strength: Double) throws {
    guard let pitch, pitch === thrower, let id = contact, pitch.isMeterContact(id) else { cancel(); return }
    defer { cancel() }
    let pull = 0.09 + 0.19 * max(0, min(1, strength))
    let release = ((pitch.dial.releaseLo ?? 55) + (pitch.dial.releaseHi ?? 75)) / 1200
    _ = try sample(.down, .zero, 0, id)
    _ = try sample(.move, CGPoint(x: 0, y: pull), 0.30, id)
    let forward = try sample(.move, CGPoint(x: 0, y: -release), 0.385, id)
    let lifted = try sample(.up, CGPoint(x: 0, y: -release), 0.39, id)
    throwHint = forward || lifted ? "" : "Try another throw."
    try refresh()
  }

  struct HandSample {
    let offset: CGPoint
    let time: TimeInterval
  }

  /// A player who swings through the pickup point supplies the actual return
  /// path and speed. Buffer until lift so a system-cancelled drag cannot throw.
  func releaseSwing(_ samples: [HandSample]) throws {
    guard let pitch, pitch === thrower, let id = contact, pitch.isMeterContact(id), let end = samples.last else { cancel(); return }
    defer { cancel() }
    _ = try sample(.down, .zero, 0, id)
    var released = false
    for point in samples {
      released = try sample(.move, point.offset, point.time, id)
      if released || !pitch.isMeterContact(id) { break }
    }
    if !released { released = try sample(.up, end.offset, end.time, id) }
    throwHint = released ? "" : "For an assisted throw, pull toward you and let go."
    try refresh()
  }

  func spatialPreview(_ stroke: VisionDirectStroke) -> [SIMD3<Float>] {
    guard stroke.armed, let pitch else { return [] }
    let turned = pitch.scene.neighboursTurned
    return pitch.directGuide(draw: stroke.draw, finish: stroke.finishTrim, course: stroke.course).map {
      [Float(turned ? -$0.x : $0.x), Float($0.z), Float(turned ? $0.y - 4 : 4 - $0.y)]
    }
  }

  func releaseDirect(_ stroke: VisionDirectStroke) throws {
    guard let id = currentDraw, let pitch else { cancel(); return }
    defer { cancel() }
    guard let delivery = stroke.delivery() else {
      if stroke.armed { throwHint = "Wood lowered. Swing through before opening your fingers." }
      return
    }
    let released: Bool
    if let connection = online.connection {
      released = try connection.applyDirectStroke(delivery, contact: id)
    } else {
      released = try pitch.applyDirectStroke(delivery, contact: id)
    }
    throwHint = released ? "" : "Try another throw."
    try refresh()
  }

  private func sample(_ phase: PitchSession.StrokePhase, _ offset: CGPoint, _ t: Double, _ id: UInt64) throws -> Bool {
    if let connection = online.connection {
      return try connection.applyStroke(phase, offset: offset, time: t, contact: id)
    }
    return try pitch?.applyStroke(phase, offset: offset, time: t, contact: id) ?? false
  }

  func refresh() throws {
    if let replay {
      try lineBoard?.update(replay.scene)
      return
    }
    guard let pitch else { return }
    pitch.useLook(pitch.scene.look == "night" ? "night" : "day", reduced: pitch.reduceMotion)
    if atLine { try lineBoard?.update(pitch.scene, effects: pitch.effects) }
    else { try tabletop.update(pitch.scene, effects: pitch.effects) }
    revision &+= 1
  }
}
