import CoreGraphics
import Testing

@testable import KubbRenderer

@MainActor struct SpatialStrokeTests {
  @Test func aCancelledStrokeCannotThrowAfterTrackingReturns() throws {
    let pitch = try PitchSession(appVersion: "test")
    let id = try #require(pitch.beginMeterInput())
    try pitch.applyStroke(.down, offset: .zero, time: 0, contact: id)
    try pitch.applyStroke(.move, offset: CGPoint(x: 0, y: 0.25), time: 0.25, contact: id)
    try pitch.cancelInput()
    try pitch.applyStroke(.up, offset: CGPoint(x: 0, y: -0.1), time: 0.32, contact: id)
    #expect(!pitch.playing)
    #expect(pitch.trail.actions.isEmpty)
    #expect(pitch.beginMeterInput() != nil)
  }

  @Test func aCompactThrowEntersTheSharedActionTrailOnce() throws {
    let pitch = try PitchSession(appVersion: "test")
    let id = try #require(pitch.beginMeterInput())
    try pitch.applyStroke(.down, offset: .zero, time: 0, contact: id)
    try pitch.applyStroke(.move, offset: CGPoint(x: 0, y: 0.22), time: 0.3, contact: id)
    try pitch.applyStroke(.move, offset: CGPoint(x: 0, y: -0.08), time: 0.37, contact: id)
    try pitch.applyStroke(.up, offset: CGPoint(x: 0, y: -0.09), time: 0.38, contact: id)
    try pitch.applyStroke(.up, offset: .zero, time: 0.39, contact: id)
    try pitch.finishFlight()
    let action = try #require(pitch.trail.actions.first)
    #expect(pitch.trail.actions.count == 1)
    #expect(action.text.contains(#""input":"touch""#))
  }
}
