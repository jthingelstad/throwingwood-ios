import KubbEngine
import simd

/// The pitch's sample grid as triangles, each corner carrying its material tone. The
/// ground is fixed for a match (engine 1.10.0), so the coarse grid is the whole of it.
enum GroundMesh {
  typealias Vertex = SIMD4<Double>  // pitch x, pitch y, height in metres, material tone

  private static func tone(_ hard: Double, _ thick: Double, _ sx: Double, _ sy: Double) -> Double {
    let texture = 0.10 * thick - 0.065 * hard
    let light = -0.13 * sx + 0.07 * sy
    return max(-3.99, min(3.99, (texture + light) / 4))
  }

  static func triangles(_ g: PitchGround, emit: (Vertex, Vertex, Vertex) -> Void) {
    let coarse = g.h.indices.map { i in
      Vertex(g.x0 + Double(i % g.nx) * g.step, g.y0 + Double(i / g.nx) * g.step, Double(g.h[i]) / 1000,
        tone(Double(g.hard[i]), Double(g.thick[i]), Double(g.slopeX[i]), Double(g.slopeY[i])))
    }
    for row in 0..<(g.ny - 1) {
      for col in 0..<(g.nx - 1) {
        let i = row * g.nx + col
        emit(coarse[i], coarse[i + 1], coarse[i + g.nx + 1])
        emit(coarse[i], coarse[i + g.nx + 1], coarse[i + g.nx])
      }
    }
  }
}
