import CoreGraphics
import Foundation

/// Resamples a finger's measured positions for the pointer dial. UIKit delivery and
/// drawing need not run at the same rate as the dial.
public struct MeterInput {
  public static let step = 1.0 / 120
  /// Coalesced motion normally fills short gaps. Beyond this, sample the
  /// interval sparsely and limit the work even after a long stationary hold.
  private static let interpolationLimit = 0.1
  private static let sparseDurationLimit = 2.0

  public struct Sample {
    public let point: CGPoint
    public let time: TimeInterval

    public init(point: CGPoint, time: TimeInterval) {
      self.point = point
      self.time = time
    }
  }

  public struct Frame {
    public let dt: Double
    public let arm: Double?

    var json: String {
      if let arm { return #"{"dt":\#(dt),"arm":\#(arm)}"# }
      return #"{"dt":\#(dt)}"#
    }
  }

  private let layout: MeterLayout
  private let grab: CGFloat
  private let origin: TimeInterval
  private var time: TimeInterval = 0
  private var arm: Double
  private var next = MeterInput.step
  private var lastFrameTime: TimeInterval = 0
  private var lastFrameArm: Double
  private var begun = false
  private var lifted = false

  public init(layout: MeterLayout, grab: CGFloat, start: Sample) {
    self.layout = layout
    self.grab = grab
    origin = start.time
    arm = Self.angle(start.point, layout: layout, grab: grab)
    lastFrameArm = Self.pointerArm(arm)
  }

  public mutating func begin() -> [Frame] {
    guard !begun, !lifted else { return [] }
    begun = true
    return [Frame(dt: Self.step, arm: lastFrameArm)]
  }

  public mutating func append(_ sample: Sample) -> [Frame] {
    guard !lifted else { return [] }
    var frames = begin()
    frames += framesThrough(sample.time - origin, to: Self.angle(sample.point, layout: layout, grab: grab))
    return frames
  }

  /// Feed a short, observed pause at the last measured position. The caller waits
  /// for coalesced moves before inferring a pause from the lack of a callback.
  public mutating func hold(until timestamp: TimeInterval) -> [Frame] {
    guard !lifted else { return [] }
    var frames = begin()
    let end = min(timestamp - origin, lastFrameTime + Self.interpolationLimit)
    frames += framesThrough(end, to: arm)
    return frames
  }

  public mutating func finish(at sample: Sample) -> [Frame] {
    guard !lifted else { return [] }
    var frames = append(sample)
    // The finger can lift between ticks. Keep its final motion and give it the
    // actual fractional interval before the separate pointer-up frame.
    if time - lastFrameTime > 1e-7, Self.pointerArm(arm) != lastFrameArm {
      frames.append(positionFrame(arm, at: time))
    }
    frames.append(Frame(dt: Self.step, arm: nil))
    lifted = true
    return frames
  }

  private mutating func framesThrough(_ end: TimeInterval, to angle: Double) -> [Frame] {
    guard end.isFinite, angle.isFinite, end > time else { return [] }
    defer {
      time = end
      arm = angle
    }
    if end - lastFrameTime > Self.interpolationLimit + 1e-9 {
      return sparseFrames(through: end, to: angle)
    }
    let delta = layout.clock == nil ? angle - arm : Self.wrap(angle - arm)
    var frames: [Frame] = []
    while next <= end + 1e-9 {
      let fraction = min(1, max(0, (next - time) / (end - time)))
      frames.append(positionFrame(arm + delta * fraction, at: next))
      next += Self.step
    }
    return frames
  }

  private mutating func sparseFrames(through end: TimeInterval, to angle: Double) -> [Frame] {
    let start = lastFrameTime
    let startArm = lastFrameArm
    let travel = Self.pointerArm(angle) - startArm
    let delta = layout.clock == nil ? travel : Self.wrap(travel)
    // The session caps dt at 100 ms. Two seconds is enough for even the
    // entire signed linear track to stay below the engine's flick threshold.
    let duration = min(end - start, Self.sparseDurationLimit)
    let count = max(3, Int(ceil(duration / Self.interpolationLimit)))
    next = end + Self.step
    return (1...count).map { index in
      let fraction = Double(index) / Double(count)
      return positionFrame(
        startArm + delta * fraction, at: start + (end - start) * fraction, dt: duration / Double(count))
    }
  }

  private mutating func positionFrame(_ angle: Double, at timestamp: TimeInterval, dt: Double? = nil) -> Frame {
    let arm = layout.clock == nil ? Self.pointerArm(angle) : Self.wrap(angle)
    let frame = Frame(dt: dt ?? timestamp - lastFrameTime, arm: arm)
    lastFrameTime = timestamp
    lastFrameArm = arm
    return frame
  }

  private static func angle(_ point: CGPoint, layout: MeterLayout, grab: CGFloat) -> Double {
    switch layout {
    case .clock(let clock): return clock.arm(at: point)
    case .linear(let linear): return (linear.yHome + grab - point.y) / linear.scale
    }
  }

  private static func pointerArm(_ angle: Double) -> Double {
    let range = LinearMeter.tune.range
    return min(range, max(-range, angle))
  }

  private static func wrap(_ angle: Double) -> Double {
    if angle > 180 { return angle - 360 }
    if angle < -180 { return angle + 360 }
    return angle
  }
}
