import Foundation

/// The session's immutable ground samples and fixed boxes, in Team A's pitch frame.
public final class PitchGround: Decodable, Sendable {
  public struct Box: Decodable, Sendable {
    public let id, kind: String
    public let x, y, z, hx, hy, hz: Double
  }

  /// The default practice pitch may carry no explicit scene id.
  public let scene: String?
  public let flat: Bool
  public let x0, y0, step: Double
  public let nx, ny, bottom, top: Int
  public let h, hard, thick, slopeX, slopeY: [Int]
  public let obstacles: [Box]?

  public func height(x: Double, y: Double) -> Double {
    guard !flat else { return 0 }
    let u = min(Double(nx - 1), max(0, (x - x0) / step))
    let v = min(Double(ny - 1), max(0, (y - y0) / step))
    let ix = min(nx - 2, Int(u))
    let iy = min(ny - 2, Int(v))
    let dx = u - Double(ix)
    let dy = v - Double(iy)
    let i = iy * nx + ix
    let a = Double(h[i]) * (1 - dx) + Double(h[i + 1]) * dx
    let b = Double(h[i + nx]) * (1 - dx) + Double(h[i + nx + 1]) * dx
    return (a * (1 - dy) + b * dy) / 1000
  }
}

struct GroundReply: Decodable {
  let on: Bool
  let pitch: PitchGround?
}
