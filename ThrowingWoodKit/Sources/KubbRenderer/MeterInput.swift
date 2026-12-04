import CoreGraphics
import Foundation

/// A finger's measured position on the touch clock. The iPhone's clock and linear meter
/// drags that were resampled into dial frames here are gone (the timed throw is the one
/// throw, TimedThrow.swift); the Vision Pro's direct stroke and spatial play still take
/// these samples (DirectStroke.swift, SpatialPlay.swift).
public enum MeterInput {
  /// The touch clock's step: 120 samples a second.
  public static let step = 1.0 / 120

  public struct Sample {
    public let point: CGPoint
    public let time: TimeInterval

    public init(point: CGPoint, time: TimeInterval) {
      self.point = point
      self.time = time
    }
  }
}
