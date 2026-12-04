import Foundation
import KubbEngine
import Testing
import simd

@testable import KubbRenderer

/// The headset's pieces (WoodShape.swift): each one block of wood, the engine's shape to the
/// millimetre, closed and wound outward, with its paint a picture on that one surface
/// (Jamie, 2026-12-04: the Vision Pro's kubbs and king were a box with painted slabs laid
/// over it, the king's head flickering where two tops met, and the batons cut square).
struct WoodShapeTests {
  private func extent(_ m: WoodMesh) -> (lo: SIMD3<Float>, hi: SIMD3<Float>) {
    m.positions.reduce((SIMD3<Float>(repeating: .infinity), SIMD3<Float>(repeating: -.infinity))) {
      (simd_min($0.0, $1), simd_max($0.1, $1))
    }
  }

  /// Every triangle faces away from the middle (the shapes are convex), and none is
  /// degenerate.
  private func woundOutward(_ m: WoodMesh) -> Bool {
    stride(from: 0, to: m.indices.count, by: 3).allSatisfy { i in
      let a = m.positions[Int(m.indices[i])], b = m.positions[Int(m.indices[i + 1])]
      let c = m.positions[Int(m.indices[i + 2])]
      let n = simd_cross(b - a, c - a)
      return simd_length(n) > 1e-12 && simd_dot(n, (a + b + c) / 3) > 0
    }
  }

  /// A closed surface: every edge of a triangle is met, the other way round, by exactly
  /// one other triangle (no gap, no slab laid over another).
  private func closed(_ m: WoodMesh) -> Bool {
    func key(_ p: SIMD3<Float>) -> String {
      "\(Int((p.x * 1e5).rounded())),\(Int((p.y * 1e5).rounded())),\(Int((p.z * 1e5).rounded()))"
    }
    var edges: [String: Int] = [:]
    for i in stride(from: 0, to: m.indices.count, by: 3) {
      let t = (0..<3).map { key(m.positions[Int(m.indices[i + $0])]) }
      for k in 0..<3 where t[k] != t[(k + 1) % 3] { edges["\(t[k]) \(t[(k + 1) % 3])", default: 0] += 1 }
    }
    return edges.allSatisfy { e, n in
      let ends = e.split(separator: " ")
      return n == 1 && edges["\(ends[1]) \(ends[0])"] == 1
    }
  }

  @Test func aKubbAndTheKingAreTheEnginesBoxes() throws {
    let specs = try PieceSpecs.load()
    for k in [specs.kubb, specs.king] {
      let w = Float(2 * k.hx), h = Float(2 * k.hz)
      let m = WoodShape.block(width: w, height: h, bevel: Float(k.bevel))
      let (lo, hi) = extent(m)
      #expect(abs(hi.x - w / 2) < 1e-6 && abs(lo.x + w / 2) < 1e-6)
      #expect(abs(hi.z - w / 2) < 1e-6 && abs(lo.z + w / 2) < 1e-6)
      #expect(abs(hi.y - h / 2) < 1e-6 && abs(lo.y + h / 2) < 1e-6)
      #expect(woundOutward(m))
      #expect(closed(m))
      // the long edges cut as the engine cuts them: no point beyond the chamfer's plane
      let c = Float(k.bevel)
      #expect(c > 0)
      #expect(m.positions.allSatisfy { abs($0.x) + abs($0.z) <= w - c + 1e-6 })
      // one top, one foot: every triangle's normal on an end points straight along y
      for i in stride(from: 0, to: m.indices.count, by: 3) where m.parts[i / 3] != 0 {
        let n = m.normals[Int(m.indices[i])]
        #expect(abs(abs(n.y) - 1) < 1e-6)
      }
    }
  }

  @Test func aBatonIsTheEnginesWithRoundedRims() throws {
    let specs = try PieceSpecs.load()
    let b = specs.baton
    let rim = Float(b.rim > 0 ? b.rim : specs.batonRim)
    let m = WoodShape.baton(length: Float(b.length), radius: Float(b.radius), rim: rim)
    let (lo, hi) = extent(m)
    #expect(abs(hi.y - Float(b.length) / 2) < 1e-6 && abs(lo.y + Float(b.length) / 2) < 1e-6)
    #expect(abs(hi.x - Float(b.radius)) < 1e-5 && abs(lo.x + Float(b.radius)) < 1e-5)
    #expect(woundOutward(m))
    #expect(closed(m))
    // no sharp end: where the side meets an end, the rim curves back by the rim's radius
    let end = m.positions.filter { abs($0.y - Float(b.length) / 2) < 1e-6 }
    let widest = end.map { simd_length(SIMD2($0.x, $0.z)) }.max() ?? 0
    #expect(abs(widest - (Float(b.radius) - rim)) < 1e-5)
  }

  @Test func paintIsAPictureNeverASolid() {
    // the meshes have three parts at most, whatever the set
    let m = WoodShape.block(width: 0.07, height: 0.15, bevel: 0.007)
    #expect(Set(m.parts) == [0, 1, 2])
    // USA: the blue head reaches the top, the two red bands below it, wood at the foot
    let usa = WoodPaint.block(king: false, team: "A", set: "usa", look: "day", width: 0.07, height: 0.15, bevel: 0.007)
    #expect(usa.light == .lit)
    #expect(usa.sides.at(u: 0.1, v: 0.9) == 0x1f3a7a)
    #expect(usa.sides.at(u: 0.1, v: 0.73) == 0xc8102e)
    #expect(usa.sides.at(u: 0.1, v: 0.3) == WoodPaint.wood)
    #expect(usa.top.at(u: 0.5, v: 0.5) == 0x1f3a7a)
    #expect(usa.foot.at(u: 0.5, v: 0.5) == WoodPaint.wood)
    // Classic is plain wood
    let classic = WoodPaint.block(king: false, team: "A", set: "classic", look: "day", width: 0.07, height: 0.15, bevel: 0.007)
    #expect(classic.sides.at(u: 0.1, v: 0.9) == WoodPaint.wood)
  }

  @Test func theKingsCrownIsPaintedAtItsCorners() {
    let w: Float = 0.09, h: Float = 0.30, c: Float = 0.007
    let layout = BlockLayout(width: w, bevel: c)
    let king = WoodPaint.block(king: true, team: nil, set: "classic", look: "day", width: w, height: h, bevel: c)
    let corner = (layout.edges[1] + layout.edges[2]) / 2
    let face = (layout.edges[0] + layout.edges[1]) / 2
    #expect(king.sides.at(u: corner, v: 0.99) == WoodPaint.crownGold)
    #expect(king.sides.at(u: face, v: 0.99) == WoodPaint.wood)
    #expect(king.sides.at(u: corner, v: 0.8) == WoodPaint.wood)
    #expect(king.top.at(u: 0.05, v: 0.05) == WoodPaint.crownGold)
    #expect(king.top.at(u: 0.5, v: 0.5) == WoodPaint.wood)
  }

  @Test func scenesPaintTheirEdgesOnTheChamfers() {
    let w: Float = 0.07, c: Float = 0.007
    let layout = BlockLayout(width: w, bevel: c)
    let corner = (layout.edges[1] + layout.edges[2]) / 2
    let face = (layout.edges[0] + layout.edges[1]) / 2
    let bw = WoodPaint.block(king: false, team: "A", set: "usa", look: "bw", width: w, height: 0.15, bevel: c)
    #expect(bw.light == .unlit)
    #expect(bw.sides.at(u: corner, v: 0.5) == 0x000000)
    #expect(bw.sides.at(u: face, v: 0.5) == 0xffffff)
    let neon = WoodPaint.block(king: false, team: "B", set: "usa", look: "neon", width: w, height: 0.15, bevel: c)
    #expect(neon.light == .glowing)
    #expect(neon.glowSides?.at(u: corner, v: 0.5) == SpatialPalette.technoTeam["B"])
    #expect(neon.glowSides?.at(u: face, v: 0.5) != SpatialPalette.technoTeam["B"])
  }
}
