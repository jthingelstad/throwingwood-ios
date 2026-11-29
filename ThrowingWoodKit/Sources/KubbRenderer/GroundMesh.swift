import KubbEngine
import simd

/// Adjacent strips share exactly the same vertices. At the trail boundary
/// triangles join the many fine knots to one column of untouched coarse cells.
enum GroundMesh {
  typealias Vertex = SIMD4<Double>  // pitch x, pitch y, height in metres, material tone

  private static func tone(_ hard: Double, _ thick: Double, _ sx: Double, _ sy: Double, detailWeight: Double = 0) -> Double {
    let texture = 0.10 * thick - 0.065 * hard
    let light = -0.13 * sx + 0.07 * sy
    // A heel wall can use stronger bands. Preserve the coarse material palette elsewhere.
    let limit = 3.99 + 6 * detailWeight
    return max(-limit, min(limit, (texture + light) / 4))
  }

  private static func axis(_ origin: Double, _ step: Double, _ count: Int) -> [Double] {
    (0..<count).map { origin + Double($0) * step }
  }

  // Coarse and fine origins may differ by a few ulps at a shared knot.
  private static func distinct(_ coordinates: [Double]) -> [Double] {
    coordinates.sorted().reduce(into: []) { sorted, value in
      if sorted.last.map({ value - $0 > 1e-9 }) ?? true { sorted.append(value) }
    }
  }

  private static func join(_ lower: [Vertex], _ upper: [Vertex], axis: Int, emit: (Vertex, Vertex, Vertex) -> Void) {
    var i = 0, j = 0
    while i + 1 < lower.count || j + 1 < upper.count {
      let nextLower = i + 1 < lower.count ? lower[i + 1][axis] : .infinity
      let nextUpper = j + 1 < upper.count ? upper[j + 1][axis] : .infinity
      if abs(nextLower - nextUpper) < 1e-9 {
        emit(lower[i], lower[i + 1], upper[j + 1])
        emit(lower[i], upper[j + 1], upper[j])
        i += 1
        j += 1
      } else if nextLower < nextUpper {
        emit(lower[i], lower[i + 1], upper[j])
        i += 1
      } else {
        emit(lower[i], upper[j + 1], upper[j])
        j += 1
      }
    }
  }

  static func triangles(_ g: PitchGround, emit: (Vertex, Vertex, Vertex) -> Void) {
    let xs = axis(g.x0, g.step, g.nx), ys = axis(g.y0, g.step, g.ny)
    let coarse = g.h.indices.map { i in
      Vertex(xs[i % g.nx], ys[i / g.nx], Double(g.h[i]) / 1000,
        tone(Double(g.hard[i]), Double(g.thick[i]), Double(g.slopeX[i]), Double(g.slopeY[i])))
    }
    func coarseColumns(_ columns: Range<Int>) {
      for row in 0..<(g.ny - 1) {
        for col in columns {
          let i = row * g.nx + col
          emit(coarse[i], coarse[i + 1], coarse[i + g.nx + 1])
          emit(coarse[i], coarse[i + g.nx + 1], coarse[i + g.nx])
        }
      }
    }
    guard let detail = g.detail, !detail.isEmpty else {
      coarseColumns(0..<(g.nx - 1))
      return
    }

    let x0 = detail.map { $0.x0 - $0.step }.min()!, x1 = detail.map { $0.x1 + $0.step }.max()!
    let left = xs.lastIndex { $0 < x0 } ?? 0, right = xs.firstIndex { $0 > x1 } ?? (g.nx - 1)
    let stripX = Array(xs[left...right])
    let fineY = detail.flatMap { axis($0.y0 - $0.step, $0.step, $0.ny + 2) }
    let knotsY = distinct(ys + fineY.filter { $0 > ys[0] && $0 < ys[g.ny - 1] })
    func row(_ y: Double) -> [Vertex] {
      let active = detail.filter { $0.y0 - $0.step - 1e-9 <= y && y <= $0.y1 + $0.step + 1e-9 }
      let fineX = active.flatMap { axis($0.x0 - $0.step, $0.step, $0.nx + 2) }
      let knots = fineX.isEmpty ? stripX : distinct(stripX + fineX.filter { $0 > xs[left] && $0 < xs[right] })
      return knots.map { x in
        let s = g.surface(x: x, y: y)
        return Vertex(x, y, s.height, tone(s.hard, s.thick, s.slopeX, s.slopeY, detailWeight: s.detailWeight))
      }
    }
    var lower = row(knotsY[0])
    var west = [lower[0]], east = [lower[lower.count - 1]]
    for y in knotsY.dropFirst() {
      let upper = row(y)
      join(lower, upper, axis: 0, emit: emit)
      west.append(upper[0])
      east.append(upper[upper.count - 1])
      lower = upper
    }
    // Transposing the strip's axes reverses winding. Keep every face CCW.
    if left > 0 {
      coarseColumns(0..<(left - 1))
      join(ys.indices.map { coarse[$0 * g.nx + left - 1] }, west, axis: 1) { emit($0, $2, $1) }
    }
    if right < g.nx - 1 {
      join(east, ys.indices.map { coarse[$0 * g.nx + right + 1] }, axis: 1) { emit($0, $2, $1) }
      coarseColumns((right + 1)..<(g.nx - 1))
    }
  }
}
