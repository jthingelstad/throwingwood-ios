import CoreGraphics
import Foundation
import KubbEngine
import simd

/// The material contours on the sampled surface. Split a triangle at each tone
/// it crosses so a change in grit follows the field, without a visible grid.
final class GroundMaterial {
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
  struct Patch {
    let faces: [Face]
    let contours: [Face]
    let vertices: [Int]
  }
  let vertices: [V3]
  let patches: [Patch]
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
            // Always intersect the shared edge in the same direction on both faces.
            let (lo, hi) = previous.w < point.w ? (previous, point) : (point, previous)
            let edge = lo + (hi - lo) * ((level - lo.w) / (hi.w - lo.w))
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
    // Adjacent faces of one tone share edges. Remove opposite pairs once so Quartz
    // fills the contours, including holes, instead of rasterizing every triangle.
    // Keep small patches so only patches that cross the eye's near plane need
    // per-face clipping (the clipped faces contribute a new boundary there).
    let tiles = Dictionary(grouping: faces) { face in
      let p = vertices[indices[face.corners.lowerBound]]
      return SIMD2<Int>(Int(floor(p.x / 2)), Int(floor(p.y / 2)))
    }
    self.patches = tiles.values.map { faces in
      let used = Set(faces.flatMap { indices[$0.corners] })
      let contours = Dictionary(grouping: faces, by: \.tone).flatMap { tone, group in
        Self.contours(of: group, tone: tone, indices: &indices)
      }
      return Patch(faces: faces, contours: contours, vertices: Array(used))
    }
    self.vertices = vertices
    self.indices = indices
  }

  /// The nonzero winding rule counts each directed edge. Cancelling its reverse
  /// preserves the winding at every pixel, including at holes and touching rings.
  private static func contours(of faces: [Face], tone: Int, indices: inout [Int]) -> [Face] {
    var balance: [SIMD2<Int>: Int] = [:]
    for face in faces {
      var a = indices[face.corners.upperBound - 1]
      for b in indices[face.corners] {
        if a != b {
          let edge = SIMD2(min(a, b), max(a, b))
          let count = balance[edge, default: 0] + (a < b ? 1 : -1)
          balance[edge] = count == 0 ? nil : count
        }
        a = b
      }
    }

    var outgoing: [Int: [Int]] = [:]
    for (edge, count) in balance {
      let (start, end) = count > 0 ? (edge.x, edge.y) : (edge.y, edge.x)
      outgoing[start, default: []].append(contentsOf: repeatElement(end, count: abs(count)))
    }
    var rings: [Face] = []
    while let start = outgoing.first?.key {
      let offset = indices.count
      var vertex = start
      // Each original face was closed. Each surviving arrival has a departure.
      repeat {
        indices.append(vertex)
        let next = outgoing[vertex]!.removeLast()
        if outgoing[vertex]!.isEmpty { outgoing[vertex] = nil }
        vertex = next
      } while vertex != start
      rings.append(Face(corners: offset..<indices.count, tone: tone))
    }
    return rings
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
    for patch in material.patches {
      let crosses = patch.vertices.contains { view[$0].z < near }
      if crosses && !patch.vertices.contains(where: { view[$0].z >= near }) { continue }
      for face in crosses ? patch.faces : patch.contours {
        shape.removeAll(keepingCapacity: true)
        if crosses {
          var a = view[material.indices[face.corners.upperBound - 1]]
          for i in face.corners {
            let k = material.indices[i], b = view[k]
            if (a.z >= near) != (b.z >= near) {
              shape.append(projection.screen(a + (b - a) * ((near - a.z) / (b.z - a.z))))
            }
            if b.z >= near { shape.append(screen[k]) }
            a = b
          }
        } else {
          for i in face.corners { shape.append(screen[material.indices[i]]) }
        }
        if shape.count >= 3 {
          let path = bands[face.tone + levels]
          path.addLines(between: shape)
          path.closeSubpath()
        }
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
