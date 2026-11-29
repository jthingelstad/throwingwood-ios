import CoreGraphics
import Foundation
import KubbEngine
import simd

/// The material contours on the sampled surface. Split a triangle at each tone
/// it crosses so a change in grit follows the field, without a visible grid.
private final class GroundMaterial {
  // NSCache synchronizes readers; instances contain only immutable vertices.
  nonisolated(unsafe) private static let cache: NSCache<PitchGround, GroundMaterial> = {
    let cache = NSCache<PitchGround, GroundMaterial>()
    cache.countLimit = 4
    return cache
  }()

  static func drawing(_ ground: PitchGround) -> GroundMaterial {
    if let drawing = cache.object(forKey: ground) { return drawing }
    let drawing = GroundMaterial(ground)
    cache.setObject(drawing, forKey: ground)
    return drawing
  }

  struct Face {
    let corners: Range<Int>
    let tone: Int
  }
  let vertices: [V3]
  let faces: [Face]
  let indices: [Int]

  private init(_ g: PitchGround) {
    typealias Sample = SIMD4<Double>
    var faces: [Face] = []
    var vertices: [V3] = []
    var indices: [Int] = []
    var ids: [V3: Int] = [:]
    func save(_ points: [Sample], _ tone: Int) {
      guard points.count >= 3, tone != 0 else { return }
      let start = indices.count
      for p in points {
        let vertex = V3(p.x, p.y, p.z)
        if let id = ids[vertex] { indices.append(id) }
        else {
          ids[vertex] = vertices.count
          indices.append(vertices.count)
          vertices.append(vertex)
        }
      }
      faces.append(Face(corners: start..<indices.count, tone: tone))
    }
    func triangle(_ a: Sample, _ b: Sample, _ c: Sample) {
      var upper = [a, b, c]
      let low = Int(floor(min(a.w, b.w, c.w)))
      let high = Int(floor(max(a.w, b.w, c.w)))
      for tone in low..<high {
        let level = Double(tone + 1)
        var below: [Sample] = []
        var above: [Sample] = []
        var previous = upper.last!
        for point in upper {
          if (point.w < level) != (previous.w < level) {
            let edge =
              previous + (point - previous) * ((level - previous.w) / (point.w - previous.w))
            below.append(edge)
            above.append(edge)
          }
          if point.w < level { below.append(point) } else { above.append(point) }
          previous = point
        }
        save(below, tone)
        upper = above
      }
      save(upper, high)
    }
    GroundMesh.triangles(g, emit: triangle)
    self.faces = faces
    self.vertices = vertices
    self.indices = indices
  }
}

extension Painter {
  func terrainPatches() {
    guard let g = projection.terrain, !g.flat, !mono else { return }
    let levels = g.detail?.isEmpty == false ? 10 : 4
    let bands = (0..<(2 * levels)).map { _ in CGMutablePath() }
    let material = GroundMaterial.drawing(g)
    let view = material.vertices.map { p in
      projection.view(projection.turned ? V3(-p.x, 8 - p.y, p.z) : p)
    }
    let near = PitchProjection.near
    let screen = view.map { $0.z >= near ? projection.screen($0) : .zero }
    var shape: [CGPoint] = []
    for face in material.faces {
      shape.removeAll(keepingCapacity: true)
      var a = view[material.indices[face.corners.upperBound - 1]]
      for i in face.corners {
        let k = material.indices[i], b = view[k]
        if (a.z >= near) != (b.z >= near) {
          shape.append(projection.screen(a + (b - a) * ((near - a.z) / (b.z - a.z))))
        }
        if b.z >= near { shape.append(screen[k]) }
        a = b
      }
      if shape.count >= 3 {
        let path = bands[face.tone + levels]
        path.addLines(between: shape)
        path.closeSubpath()
      }
    }
    ctx.saveGState()
    ctx.setShouldAntialias(false)
    for (i, band) in bands.enumerated() where !band.isEmpty {
      fill(band, i > levels ? white : ink, alpha: 0.018 * Double(abs(i - levels)))
    }
    ctx.restoreGState()
  }
}
