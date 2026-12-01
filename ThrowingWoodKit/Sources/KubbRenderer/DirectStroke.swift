import CoreGraphics
import Foundation

/// A relative draw and forward stroke. Distances are measured in fractions of
/// the usable draw travel so a short window can give the hand the same range.
public struct DirectStroke {
  static let drawDegrees = 124.0
  public struct Delivery: Equatable {
    public struct Step: Equatable {
      let time: Double
      let position: Double
    }

    public let forward: [Step]
    public let draw: Double
    public let speed: Double
    public let finish: Double
    public let lean: Double
    public let bend: Double
    public let course: Double

    public init(draw: Double, speed: Double, finish: Double, lean: Double, bend: Double, forward: [Step] = [], course: Double = 0) {
      (self.draw, self.speed, self.finish, self.lean, self.bend) = (draw, speed, finish, lean, bend)
      self.forward = forward
      self.course = course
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
  public var forwardProgress: Double { max(0, (start.point.y - last.point.y) / travel + draw) }
  public var finishTrim: Double { finishTrim(at: last.point.y) }
  public var finishMark: CGFloat { start.point.y - 0.21 * travel }
  public var readyToRelease: Bool { releaseSpeed(at: last) != nil }

  /// UIKit may give several ordered points the same delivery time. Distribute
  /// that run over the available interval, preserving the callback's endpoint.
  @discardableResult public mutating func append(
    coalesced: [MeterInput.Sample], endingAt end: MeterInput.Sample
  ) -> MeterInput.Sample {
    guard end.time.isFinite else { return last }
    if end.time <= last.time {
      if end.time == last.time, end.point != last.point {
        append(.init(point: end.point, time: last.time + MeterInput.step))
      }
      return last
    }
    let previous = last.time
    var samples = coalesced.enumerated()
      .filter { $0.element.time > previous && $0.element.time <= end.time }
      .sorted { a, b in a.element.time == b.element.time ? a.offset < b.offset : a.element.time < b.element.time }
      .map(\.element)
    if samples.last?.point != end.point || samples.last?.time != end.time { samples.append(end) }
    var i = 0
    while i < samples.count {
      var j = i + 1
      while j < samples.count && samples[j].time == samples[i].time { j += 1 }
      let upper = samples[i].time
      let lower = max(last.time, upper - 0.20)
      for k in i..<j {
        let fraction = Double(k - i + 1) / Double(j - i)
        let time = lower + (upper - lower) * fraction
        append(.init(point: samples[k].point, time: time))
      }
      i = j
    }
    return last
  }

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

  public var heading: (lean: Double, bend: Double, course: Double) {
    guard let end = forward.last, let rear = forward.first else { return (0, 0, 0) }
    let swing = rear.point.y - end.point.y
    guard swing >= 14 else { return (0, 0, 0) }
    let segment = min(0.18 * travel, swing / 2)
    let y = end.point.y
    let mid = sample(atY: y + segment)
    let before = heading(endingAt: y + segment, distance: segment)
    let late = heading(endingAt: y, distance: segment)
    let whole = atan2(Double(mid.point.x - rear.point.x), rear.point.y - mid.point.y) * 180 / .pi
    let course = min(10, max(-10, Self.deadBand(whole, 7) * 0.45))
    return (Self.deadBand(late - course, 5), Self.deadBand(late - before, 9), course)
  }

  public mutating func finish(at sample: MeterInput.Sample) -> Delivery? {
    append(sample)
    guard let speed = releaseSpeed(at: sample), let end = forward.last, let rear = forward.first else { return nil }
    let side = heading
    let length = rear.point.y - end.point.y
    var time = 0.0
    var previous = rear.time
    let path = forward.dropFirst().map { point in
      time += min(0.10, point.time - previous)
      previous = point.time
      return Delivery.Step(time: time, position: (rear.point.y - point.point.y) / length)
    }
    return Delivery(
      draw: min(1.45, draw), speed: min(8, speed),
      finish: finishTrim(at: end.point.y),
      lean: side.lean, bend: side.bend, forward: path, course: side.course)
  }

  private func heading(endingAt y: CGFloat, distance: Double) -> Double {
    // Fit the slope through equally spaced marks on the path. A single
    // noisy sample at either end cannot set the wood's angle on its own.
    let a = sample(atY: y + distance).point.x
    let b = sample(atY: y + 0.75 * distance).point.x
    let c = sample(atY: y + 0.25 * distance).point.x
    let d = sample(atY: y).point.x
    let change = (2 * (d - a) + c - b) / 2.5
    return atan2(Self.deadBand(change, 4.5), distance) * 180 / .pi
  }

  private func finishTrim(at y: CGFloat) -> Double {
    let offset = Self.deadBand(finishMark - y, 0.045 * travel)
    return max(-1, min(1, offset / (0.30 * travel)))
  }

  private func releaseSpeed(at sample: MeterInput.Sample) -> Double? {
    guard armed, let end = forward.last, let rear = forward.first,
      sample.time - end.time <= 0.14,
      sample.point.y - end.point.y <= 8,
      rear.point.y - end.point.y >= max(18, 0.60 * (back.y - start.point.y))
    else { return nil }
    let begin = self.sample(atY: min(rear.point.y, end.point.y + 0.28 * travel))
    let velocity = (begin.point.y - end.point.y) / max(0.012, end.time - begin.time)
    let speed = velocity / travel
    return speed >= 1.65 ? speed : nil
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

extension DirectStroke.Delivery {
  /// Use the measured shape of the return, scaled to the planned release. Feed
  /// only longitudinal travel to touch.lua because the technique trim is
  /// supplied through the plan, where the engine can bound it.
  func frames(release: Double, minimum: Double, maximum: Double) -> String {
    let back = min(165, max(31, DirectStroke.drawDegrees * draw))
    let stop = min(150, maximum, max(2, minimum, release + 28 * finish))
    let width = back + stop
    let raw = forward.isEmpty ? [Step(time: width / 850, position: 1)] : forward
    var previous = Step(time: 0, position: 0)
    var peak = 0.0
    for step in raw {
      peak = max(peak, width * (step.position - previous.position) / max(0.008, step.time - previous.time))
      previous = step
    }
    let intended = min(1200, 820 + 56 * speed)
    let stretch = peak / intended
    let prefix = #"{"dt":0,"touch":[{"phase":"down","x":0,"y":0,"t":0},{"phase":"move","x":0,"y":\#(back / 600),"t":0.25}"#
    let moves = raw.map { step in
      let offset = (back - width * step.position) / 600
      return #",{"phase":"move","x":0,"y":\#(offset),"t":\#(0.25 + step.time * stretch)}"#
    }.joined()
    let end = 0.25 + (raw.last?.time ?? 0) * stretch + 0.0001
    return prefix + moves + #",{"phase":"up","x":0,"y":\#(-stop / 600),"t":\#(end)}]}"#
  }
}

extension DirectStroke {
  static func rotate(x: Double, y: Double, course: Double) -> (x: Double, y: Double) {
    let a = course * .pi / 180
    return (x * cos(a) + y * sin(a), y * cos(a) - x * sin(a))
  }
}
