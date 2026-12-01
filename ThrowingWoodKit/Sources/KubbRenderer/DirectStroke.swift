import CoreGraphics
import Foundation

/// A relative draw and forward stroke. Distances are measured in fractions of
/// the usable draw travel so a short window can give the hand the same range.
public struct DirectStroke {
  public struct Delivery: Equatable {
    public let draw: Double
    public let speed: Double
    public let finish: Double
    public let lean: Double
    public let bend: Double

    public init(draw: Double, speed: Double, finish: Double, lean: Double, bend: Double) {
      (self.draw, self.speed, self.finish, self.lean, self.bend) = (draw, speed, finish, lean, bend)
    }
  }

  public let start: MeterInput.Sample
  public let travel: Double
  public private(set) var last: MeterInput.Sample
  public private(set) var back: CGPoint
  /// The forward path is stored by vertical distance through the stroke. Small
  /// reversals do not add speed, lean or bend.
  private var forward: [MeterInput.Sample] = []

  public init(start: MeterInput.Sample, travel: Double) {
    self.start = start
    self.travel = max(1, travel)
    last = start
    back = start.point
  }

  public var draw: Double { Double(back.y - start.point.y) / travel }
  public var armed: Bool { back.y - start.point.y >= max(10, 0.12 * travel) }
  public var finishMark: CGFloat { start.point.y - 0.18 * travel }

  public mutating func append(_ sample: MeterInput.Sample) {
    guard sample.time.isFinite, sample.point.x.isFinite, sample.point.y.isFinite,
      sample.time > last.time else { return }
    if sample.point.y >= back.y {
      back = sample.point
      forward = [sample]
    } else if armed && sample.point.y < (forward.last?.point.y ?? back.y) {
      // A pause at the rear should not lower the speed of the return.
      if forward.count == 1, last.point.y == back.y { forward[0] = last }
      forward.append(sample)
    }
    last = sample
  }

  public var heading: (lean: Double, bend: Double) {
    guard let end = forward.last, let rear = forward.first else { return (0, 0) }
    let swing = rear.point.y - end.point.y
    guard swing >= 14 else { return (0, 0) }
    let segment = min(0.14 * travel, swing / 2)
    let mid = sample(atY: end.point.y + segment)
    let early = sample(atY: end.point.y + 2 * segment)
    let before = atan2(Double(mid.point.x - early.point.x), segment) * 180 / .pi
    let late = atan2(Double(end.point.x - mid.point.x), segment) * 180 / .pi
    return (Self.deadBand(late, 5), Self.deadBand(late - before, 9))
  }

  public mutating func finish(at sample: MeterInput.Sample) -> Delivery? {
    append(sample)
    guard armed, let end = forward.last, let rear = forward.first,
      sample.time - end.time <= 0.14,
      sample.point.y - end.point.y <= 8,
      rear.point.y - end.point.y >= max(18, 0.60 * (back.y - start.point.y))
    else { return nil }
    let begin = self.sample(atY: min(rear.point.y, end.point.y + 0.28 * travel))
    let velocity = (begin.point.y - end.point.y) / max(0.012, end.time - begin.time)
    let speed = velocity / travel
    guard speed >= 1.65 else { return nil }
    let side = heading
    return Delivery(
      draw: min(1.45, draw), speed: min(8, speed),
      finish: max(-1, min(1, (finishMark - end.point.y) / (0.34 * travel))),
      lean: side.lean, bend: side.bend)
  }

  private func sample(atY y: CGFloat) -> MeterInput.Sample {
    // Searches from the finish, where both speed and angle are measured.
    for i in forward.indices.dropFirst().reversed() where forward[i - 1].point.y >= y {
      let a = forward[i - 1], b = forward[i]
      let f = (a.point.y - y) / (a.point.y - b.point.y)
      return .init(point: CGPoint(x: a.point.x + f * (b.point.x - a.point.x), y: y),
        time: a.time + f * (b.time - a.time))
    }
    return forward[0]
  }

  private static func deadBand(_ value: Double, _ threshold: Double) -> Double {
    value.sign == .minus ? min(0, value + threshold) : max(0, value - threshold)
  }
}
