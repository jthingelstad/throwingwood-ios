import KubbRenderer
import SwiftUI

/// Keep the gesture in the volume's plane or in the throwing line's fixed
/// player frame. The shared mapper takes point-sized distances, so use mm.
struct VisionDirectStroke {
  let travel: Double
  let tabletop: Bool

  private var started: Date = .distantPast
  private var stroke: DirectStroke?
  private var highestForward: Float = 0
  private var heightAtFinish: Float = 0

  var armed: Bool { stroke?.armed == true }
  var draw: Double { stroke?.draw ?? 0 }
  var forwardProgress: Double { stroke?.forwardProgress ?? 0 }
  var finishTrim: Double {
    if tabletop { return forwardProgress > draw * 0.65 ? stroke?.finishTrim ?? 0 : 0 }
    let rise = Double(heightAtFinish) / (0.32 * travel)
    return abs(rise) < 0.10 ? 0 : max(-1, min(1, rise))
  }
  var bend: Double { stroke?.heading.bend ?? 0 }
  var course: Double { stroke?.heading.course ?? 0 }
  var lean: Float {
    guard let heading = stroke?.heading else { return 0 }
    return Float(max(-22, min(22, heading.lean))) * .pi / 180
  }

  mutating func start(at time: Date) {
    started = time
    highestForward = 0
    heightAtFinish = 0
    stroke = DirectStroke(start: .init(point: .zero, time: 0), travel: travel * 1_000)
  }

  mutating func record(_ offset: SIMD3<Float>, at time: Date) {
    let down = tabletop ? -offset.y : offset.z
    let sample = MeterInput.Sample(point: CGPoint(x: Double(offset.x) * 1_000, y: Double(down) * 1_000),
                                   time: time.timeIntervalSince(started))
    if let stroke, sample.time > stroke.last.time {
      // A newly drawn backswing starts a fresh finish-height measurement.
      if sample.point.y >= stroke.back.y {
        highestForward = -down
        heightAtFinish = offset.y
      } else if -down > highestForward {
        highestForward = -down
        heightAtFinish = offset.y
      }
    }
    stroke?.append(sample)
  }

  func delivery() -> DirectStroke.Delivery? {
    guard var stroke, stroke.last.time <= 4, let delivery = stroke.finish(at: stroke.last) else { return nil }
    if tabletop { return delivery }
    return .init(draw: delivery.draw, speed: delivery.speed, finish: finishTrim,
                 lean: delivery.lean, bend: delivery.bend, forward: delivery.forward, course: delivery.course)
  }
}
