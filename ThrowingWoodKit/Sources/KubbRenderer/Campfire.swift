import CoreGraphics
import simd

extension Painter {
  /// Split logs in pitch space. Only the flame turns to face the camera.
  func drawCampfire(_ light: V3) {
    let base = V3(light.x, 4, projection.height(light.x, 4))
    let c = projection.c
    let ends = [[0, 2, 6, 4], [1, 3, 7, 5], [0, 1, 5, 4], [2, 3, 7, 6], [4, 5, 7, 6]]
    for (level, angle) in [0.48, -0.82].enumerated() {
      let along = V3(cos(angle), sin(angle), 0), across = V3(-along.y, along.x, 0)
      let center = base + V3(0, 0, 0.062 + Double(level) * 0.10)
      let axes = [-along, along, -across, across, V3(0, 0, 1)]
      let points: [V3] = (0..<8).map { i in
        let end = (i & 1 == 0 ? -0.41 : 0.41) * along
        let side = (i & 2 == 0 ? -0.066 : 0.066) * across
        return center + end + side + V3(0, 0, i & 4 == 0 ? -0.06 : 0.06)
      }
      for (index, face) in ends.enumerated() where dot(c.eye - points[face[0]], axes[index]) > 0 {
        fill(poly(face.map { points[$0] }), index < 2 ? 0xcd8b57 : (index == 4 ? 0x915535 : 0x563628))
      }
    }
    let root = base + V3(0, 0, 0.19)
    let right = V3(c.rx, c.ry, 0)
    let outline = [V2(-0.65, 0), V2(-1, 0.24), V2(-0.75, 0.63), V2(-0.48, 0.42),
                   V2(0, 1), V2(0.35, 0.45), V2(0.77, 0.68), V2(0.64, 0.42),
                   V2(1, 0.23), V2(0.65, 0)]
    for (width, height, color) in [(0.22, 1.0, 0xe16b35), (0.155, 0.68, 0xffb653), (0.076, 0.38, 0xffe7a1)] {
      fill(poly(outline.map { root + right * ($0.x * width) + (light - root) * ($0.y * height) }), color)
    }
  }
}
