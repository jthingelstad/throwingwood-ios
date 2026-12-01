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

  /// Fine samples contain absolute heights in mm and slopes in mm/m. Only the
  /// coarse grid supplies hardness and thickness. All coordinates are Team A's.
  public struct Detail: Decodable, Sendable {
    public let x0, y0, step: Double
    public let nx, ny: Int
    public let h, slopeX, slopeY: [Int]
    private enum CodingKeys: String, CodingKey { case x0, y0, step, nx, ny, h, slopeX, slopeY }

    public init(from decoder: Decoder) throws {
      let c = try decoder.container(keyedBy: CodingKeys.self)
      x0 = try c.decode(Double.self, forKey: .x0)
      y0 = try c.decode(Double.self, forKey: .y0)
      step = try c.decode(Double.self, forKey: .step)
      nx = try c.decode(Int.self, forKey: .nx)
      ny = try c.decode(Int.self, forKey: .ny)
      h = try c.decode([Int].self, forKey: .h)
      slopeX = try c.decode([Int].self, forKey: .slopeX)
      slopeY = try c.decode([Int].self, forKey: .slopeY)
      let (count, overflow) = nx.multipliedReportingOverflow(by: ny)
      guard !overflow, nx >= 2, ny >= 2, step > 0, x1.isFinite, y1.isFinite,
        count == h.count, count == slopeX.count, count == slopeY.count
      else { throw DecodingError.dataCorruptedError(forKey: .h, in: c, debugDescription: "Invalid fine ground grid") }
    }

    public var x1: Double { x0 + Double(nx - 1) * step }
    public var y1: Double { y0 + Double(ny - 1) * step }
  }

  public let detail: [Detail]?

  fileprivate init(copy: PitchGround, top: Int, bottom: Int, detail: [Detail]?) {
    scene = copy.scene
    flat = copy.flat
    x0 = copy.x0
    y0 = copy.y0
    step = copy.step
    nx = copy.nx
    ny = copy.ny
    self.top = top
    self.bottom = bottom
    h = copy.h
    hard = copy.hard
    thick = copy.thick
    slopeX = copy.slopeX
    slopeY = copy.slopeY
    obstacles = copy.obstacles
    self.detail = detail
  }

  private struct Cell {
    let i, nx: Int
    let dx, dy: Double

    init(_ x: Double, _ y: Double, _ x0: Double, _ y0: Double, _ step: Double, _ nx: Int, _ ny: Int) {
      let u = min(Double(nx - 1), max(0, (x - x0) / step))
      let v = min(Double(ny - 1), max(0, (y - y0) / step))
      let col = min(nx - 2, Int(u)), row = min(ny - 2, Int(v))
      self.nx = nx
      i = row * nx + col
      dx = u - Double(col)
      dy = v - Double(row)
    }

    func value(_ samples: [Int]) -> Double {
      let a = Double(samples[i]) * (1 - dx) + Double(samples[i + 1]) * dx
      let b = Double(samples[i + nx]) * (1 - dx) + Double(samples[i + nx + 1]) * dx
      return a * (1 - dy) + b * dy
    }
  }

  // A fine border is sampled from the actual ground and can differ from the
  // decimated coarse field at that point. Join to coarse over one outer cell.
  private func fineSample(_ x: Double, _ y: Double) -> (Detail, Cell, Double)? {
    guard let detail else { return nil }
    var result: (Detail, Cell, Double)?
    for patch in detail {
      let edgeX = max(patch.x0 - x, x - patch.x1, 0)
      let edgeY = max(patch.y0 - y, y - patch.y1, 0)
      guard edgeX < patch.step, edgeY < patch.step else { continue }
      let weight = (1 - edgeX / patch.step) * (1 - edgeY / patch.step)
      if weight > (result?.2 ?? 0) {
        result = (patch, Cell(x, y, patch.x0, patch.y0, patch.step, patch.nx, patch.ny), weight)
        if weight == 1 { break }
      }
    }
    return result
  }

  public func height(x: Double, y: Double) -> Double {
    guard !flat else { return 0 }
    let coarse = Cell(x, y, x0, y0, step, nx, ny).value(h)
    guard let (patch, cell, weight) = fineSample(x, y) else { return coarse / 1000 }
    return (coarse + weight * (cell.value(patch.h) - coarse)) / 1000
  }

  /// One mesh vertex. Read material from the base field even inside a heel.
  public func surface(x: Double, y: Double) -> (height: Double, hard: Double, thick: Double, slopeX: Double, slopeY: Double, detailWeight: Double) {
    let coarse = Cell(x, y, x0, y0, step, nx, ny)
    var z = coarse.value(h), sx = coarse.value(slopeX), sy = coarse.value(slopeY)
    let fine = fineSample(x, y)
    if let (patch, cell, weight) = fine {
      z += weight * (cell.value(patch.h) - z)
      sx += weight * (cell.value(patch.slopeX) - sx)
      sy += weight * (cell.value(patch.slopeY) - sy)
    }
    return (z / 1000, coarse.value(hard), coarse.value(thick), sx, sy, fine?.2 ?? 0)
  }

}

struct GroundReply: Decodable {
  let on: Bool
  let pitch: PitchGround?
  let token: Int?
  let delta: Delta?

  struct Delta: Decodable {
    let top, bottom: Int
    let detail: [Rectangle]?

    struct Rectangle: Decodable {
      let from: Int?
      let sample: PitchGround.Detail?
    }

    func pitch(from previous: PitchGround) throws -> PitchGround {
      let old = previous.detail ?? []
      let updated = try detail?.map { rectangle in
        if let sample = rectangle.sample, rectangle.from == nil { return sample }
        if rectangle.sample == nil, let index = rectangle.from, index > 0, index <= old.count {
          return old[index - 1]
        }
        throw EngineError.call(method: "groundDelta", message: "invalid detail rectangle")
      }
      return PitchGround(copy: previous, top: top, bottom: bottom, detail: updated)
    }
  }
}
