import Foundation
import simd

// The pieces as the headset draws them: each one block of wood, the shape the engine plays
// (core/body.lua; the faithful pieces of tune/faithful.lua), with its paint a picture on
// that one surface, never a second solid laid over it (Jamie, 2026-12-04: "the king is one
// piece of wood and it might be painted"). Plain simd and bytes (no RealityKit), so the
// geometry and the paint are checked in the Mac's package tests; `WoodModel` turns them
// into RealityKit models on visionOS.

/// A piece's mesh: one vertex per corner of each flat face (so faces stay crisp), its
/// normal and texture coordinate, triangles wound counter-clockwise seen from outside, and
/// each triangle's part: 0 the sides, 1 the top end, 2 the foot.
public struct WoodMesh: Sendable {
  public var positions: [SIMD3<Float>] = []
  public var normals: [SIMD3<Float>] = []
  public var uvs: [SIMD2<Float>] = []
  public var indices: [UInt32] = []
  public var parts: [UInt32] = []

  public enum Part: UInt32, Sendable { case side = 0, top = 1, foot = 2 }

  /// Adds a flat polygon (convex, its corners in order either way round), wound so it faces
  /// `outward`.
  mutating func face(_ corners: [SIMD3<Float>], _ uv: [SIMD2<Float>], outward: SIMD3<Float>, part: Part) {
    var n = simd_cross(corners[1] - corners[0], corners[2] - corners[0])
    var p = corners, t = uv
    if simd_dot(n, outward) < 0 { p.reverse(); t.reverse(); n = -n }
    let normal = simd_normalize(simd_length(n) > 1e-12 ? n : outward)
    let base = UInt32(positions.count)
    positions += p
    normals += Array(repeating: normal, count: p.count)
    uvs += t
    for i in 1..<(p.count - 1) {
      indices += [base, base + UInt32(i), base + UInt32(i + 1)]
      parts.append(part.rawValue)
    }
  }
}

public enum WoodShape {
  /// The engine's chamfer is cut off the four long edges only; the two ends' edges are
  /// eased this much (m each way), as a turned or sanded block's are. Drawn only: the
  /// engine's box keeps square ends.
  public static let endEase: Float = 0.0015

  /// A kubb or the king standing on its foot, centred: `width` across both ways, `height`
  /// along y, its four long edges chamfered `bevel` (m each way; the engine's
  /// `PieceSpecs.Kind.bevel`), its ends eased by `endEase`.
  ///
  /// Texture coordinates: on the sides and the eased edges, u runs once round the piece
  /// (`BlockLayout`) and v is the height from the foot (0) to the top (1); on each end,
  /// u and v are x and z across it (0 to 1).
  public static func block(width w: Float, height h: Float, bevel: Float) -> WoodMesh {
    let a = w / 2, e = min(endEase, h / 4)
    let c = max(min(bevel, a / 2), 0.0005)
    let layout = BlockLayout(width: w, bevel: c)
    let outer = octagon(half: a, chamfer: c)
    // the end's face: every side moved in by e (|x|, |z| <= a - e and the chamfer's line
    // e further in)
    let inner = octagon(half: a - e, chamfer: max(c - e * (2 - Float(2).squareRoot()), 0.0002))
    var m = WoodMesh()
    let y0 = -h / 2, y1 = h / 2
    for i in 0..<8 {
      let j = (i + 1) % 8
      let u0 = layout.edges[i], u1 = layout.edges[i + 1]
      let mid = (outer[i] + outer[j]) / 2
      let out = simd_normalize(SIMD3(mid.x, 0, mid.y))
      func p(_ q: SIMD2<Float>, _ y: Float) -> SIMD3<Float> { SIMD3(q.x, y, q.y) }
      // the side
      m.face(
        [p(outer[i], y0 + e), p(outer[j], y0 + e), p(outer[j], y1 - e), p(outer[i], y1 - e)],
        [SIMD2(u0, e / h), SIMD2(u1, e / h), SIMD2(u1, 1 - e / h), SIMD2(u0, 1 - e / h)],
        outward: out, part: .side)
      // the eased edges at the top and the foot
      m.face(
        [p(outer[i], y1 - e), p(outer[j], y1 - e), p(inner[j], y1), p(inner[i], y1)],
        [SIMD2(u0, 1 - e / h), SIMD2(u1, 1 - e / h), SIMD2(u1, 1), SIMD2(u0, 1)],
        outward: simd_normalize(out + SIMD3(0, 1, 0)), part: .side)
      m.face(
        [p(outer[i], y0 + e), p(outer[j], y0 + e), p(inner[j], y0), p(inner[i], y0)],
        [SIMD2(u0, e / h), SIMD2(u1, e / h), SIMD2(u1, 0), SIMD2(u0, 0)],
        outward: simd_normalize(out - SIMD3(0, 1, 0)), part: .side)
    }
    func across(_ q: SIMD2<Float>) -> SIMD2<Float> { SIMD2(q.x / w + 0.5, q.y / w + 0.5) }
    m.face(inner.map { SIMD3($0.x, y1, $0.y) }, inner.map(across), outward: SIMD3(0, 1, 0), part: .top)
    m.face(inner.map { SIMD3($0.x, y0, $0.y) }, inner.map(across), outward: SIMD3(0, -1, 0), part: .foot)
    return m
  }

  /// A baton lying along y, centred: a solid cylinder `length` long end to end and
  /// `radius` round, each end a flat face whose rim is rounded by `rim` (the engine's
  /// `batonRim`, 7 mm: a real baton's eased end, not a capsule's dome and not a sharp
  /// cut). Smooth round its side and rims; u runs round it, v from one end (0) to the
  /// other (1). One part: the sides.
  public static func baton(length: Float, radius r: Float, rim: Float, segments: Int = 32, rimSteps: Int = 4) -> WoodMesh {
    let rho = max(min(rim, r * 0.9), 0.0005)
    // the profile from the foot's rim to the top's: (distance from the axis, y, the
    // normal's radial and y parts)
    var profile: [(r: Float, y: Float, nr: Float, ny: Float)] = []
    for k in 0...rimSteps {
      let t = Float(k) / Float(rimSteps) * .pi / 2   // 0: the end face, pi/2: the side
      profile.append((r - rho + rho * sin(t), -length / 2 + rho - rho * cos(t), sin(t), -cos(t)))
    }
    for k in 0...rimSteps {
      let t = Float(k) / Float(rimSteps) * .pi / 2   // 0: the side, pi/2: the end face
      profile.append((r - rho + rho * cos(t), length / 2 - rho + rho * sin(t), cos(t), sin(t)))
    }
    var m = WoodMesh()
    let ring = segments + 1   // the seam's column twice, u 0 and 1
    for row in profile {
      for s in 0..<ring {
        let a = Float(s) / Float(segments) * 2 * .pi
        let (cs, sn) = (cos(a), sin(a))
        m.positions.append(SIMD3(row.r * cs, row.y, row.r * sn))
        m.normals.append(simd_normalize(SIMD3(row.nr * cs, row.ny, row.nr * sn)))
        m.uvs.append(SIMD2(Float(s) / Float(segments), row.y / length + 0.5))
      }
    }
    for k in 0..<(profile.count - 1) {
      for s in 0..<segments {
        let a = UInt32(k * ring + s), b = a + 1, c = a + UInt32(ring), d = c + 1
        // outward: (b - a) x (c - a) points away from the axis for this order
        m.indices += [a, c, b, b, c, d]
        m.parts += [0, 0]
      }
    }
    // the two flat ends
    for (y, up, v) in [(-length / 2, Float(-1), Float(0)), (length / 2, Float(1), Float(1))] {
      let corners = (0..<segments).map { s -> SIMD3<Float> in
        let a = Float(s) / Float(segments) * 2 * .pi
        return SIMD3((r - rho) * cos(a), y, (r - rho) * sin(a))
      }
      let uv = (0..<segments).map { SIMD2(Float($0) / Float(segments), v) }
      m.face(corners, uv, outward: SIMD3(0, up, 0), part: .side)
    }
    return m
  }

  /// The cross-section of a box `2 half` across with its corners cut `chamfer` each way,
  /// as (x, z), counter-clockwise from the +x face's far end: corner k's two points, then
  /// the next, so point 2k to 2k+1 is a chamfer and 2k+1 to 2k+2 a face.
  static func octagon(half a: Float, chamfer c: Float) -> [SIMD2<Float>] {
    [SIMD2(a, -a + c), SIMD2(a, a - c), SIMD2(a - c, a), SIMD2(-a + c, a),
     SIMD2(-a, a - c), SIMD2(-a, -a + c), SIMD2(-a + c, -a), SIMD2(a - c, -a)]
  }
}

/// Where each of a block's eight side faces falls in u, by its true width round the piece,
/// so paint keeps its size on the faces and on the chamfers.
public struct BlockLayout: Sendable {
  /// u at the start of side i (0 to 7) and, last, 1. Even sides are faces, odd sides the
  /// chamfers (octagon order: the +x face, the +x+z chamfer, the +z face, ...).
  public let edges: [Float]
  public let face: Float, chamfer: Float

  public init(width w: Float, bevel c: Float) {
    face = w - 2 * c
    chamfer = c * Float(2).squareRoot()
    let total = 4 * (face + chamfer)
    var u: Float = 0, edges: [Float] = [0]
    for i in 0..<8 {
      u += (i % 2 == 0 ? face : chamfer) / total
      edges.append(i == 7 ? 1 : u)
    }
    self.edges = edges
  }

  /// Whether u lies on a chamfer, and how far (m, along the surface) from that chamfer's
  /// middle; for a point on a face, the distance to the nearest chamfer's middle.
  public func fromCorner(_ u: Float) -> (onChamfer: Bool, metres: Float) {
    let total = 4 * (face + chamfer)
    var best = Float.infinity, on = false
    for k in 0..<4 {
      let lo = edges[2 * k + 1], hi = edges[2 * k + 2]
      let mid = (lo + hi) / 2
      var d = abs(u - mid)
      d = min(d, 1 - d)
      if d * total < best { best = d * total; on = u >= lo && u <= hi }
    }
    return (on, best)
  }
}

/// A piece's paint as pictures: RGBA rows, the first row the top of the picture (v = 1).
public struct WoodPicture: Sendable, Equatable {
  public let width: Int, height: Int
  public var pixels: [UInt8]

  init(width: Int, height: Int, fill rgb: Int) {
    self.width = width
    self.height = height
    pixels = []
    pixels.reserveCapacity(width * height * 4)
    for _ in 0..<(width * height) { pixels += Self.rgba(rgb) }
  }

  static func rgba(_ rgb: Int) -> [UInt8] {
    [UInt8((rgb >> 16) & 255), UInt8((rgb >> 8) & 255), UInt8(rgb & 255), 255]
  }

  /// The colour at u and v (0 to 1, v up), as 0xrrggbb.
  public func at(u: Float, v: Float) -> Int {
    let x = min(max(Int(u * Float(width)), 0), width - 1)
    let y = min(max(Int((1 - v) * Float(height)), 0), height - 1)
    let i = (y * width + x) * 4
    return Int(pixels[i]) << 16 | Int(pixels[i + 1]) << 8 | Int(pixels[i + 2])
  }

  mutating func paint(_ rgb: Int, where inside: (_ u: Float, _ v: Float) -> Bool) {
    let c = Self.rgba(rgb)
    for y in 0..<height {
      let v = 1 - (Float(y) + 0.5) / Float(height)
      for x in 0..<width {
        let u = (Float(x) + 0.5) / Float(width)
        if inside(u, v) {
          let i = (y * width + x) * 4
          pixels[i] = c[0]; pixels[i + 1] = c[1]; pixels[i + 2] = c[2]; pixels[i + 3] = c[3]
        }
      }
    }
  }
}

/// How a scene paints a piece: the base wood, the set's bands, the king's crown, and the
/// lines a scene draws on the edges (Techno's light, Black & White's ink). Each colour is
/// 0xrrggbb; `glow` is what an emissive scene lights.
public struct WoodPaint: Sendable {
  public enum Light: Sendable, Equatable { case lit, unlit, glowing }

  /// How the material takes the pictures: `lit` a wood material shaded by the scene,
  /// `unlit` the pictures' colours as they are (Camping's glowing pieces, Black & White),
  /// `glowing` a dark wood whose glow picture (its edges lit) is shown unlit (Techno).
  public let light: Light
  public let roughness: Float
  public let sides: WoodPicture
  public let top: WoodPicture
  public let foot: WoodPicture
  /// Techno's light: the same layout as `sides` and `top`, black where nothing glows.
  public let glowSides: WoodPicture?
  public let glowTop: WoodPicture?

  /// The king's crown as painted: a tooth 22 mm each way from each corner, 30 mm down from
  /// the top, round the corner and onto the top. Painted, never cut or stood proud: the
  /// king is the engine's 30 cm box (QA 2026-12-02, Jamie 2026-12-04).
  public static let crownReach: Float = 0.022
  public static let crownDepth: Float = 0.03
  /// The width of a scene's edge line, painted down the middle of each chamfer (m).
  public static let edgeLine: (neon: Float, bw: Float) = (0.004, 0.003)

  static let pictureWidth = 256, pictureHeight = 512, endSize = 64

  public static let wood = 0xdcb47e
  public static let marsWood = 0xe2c9a0
  public static let crownGold = 0xc9a227

  /// A kubb's or the king's paint in a scene `look` and kubb `set`, for a piece `width` by
  /// `height` chamfered `bevel`. `team` lights Techno's edges.
  public static func block(
    king: Bool, team: String?, set: String, look: String, width w: Float, height h: Float, bevel: Float
  ) -> WoodPaint {
    let layout = BlockLayout(width: w, bevel: max(min(bevel, w / 4), 0.0005))
    let light: Light, roughness: Float
    let body: Int, crown: Int
    var edge: (rgb: Int, width: Float)? = nil
    var bands: [(lo: Double, hi: Double, rgb: Int)] = []
    switch look {
    case "night":
      light = .unlit
      roughness = 1
      body = king ? SpatialPalette.campingGlow.king : SpatialPalette.campingGlow.kubb
      crown = 0xfff0b0
    case "bw":
      light = .unlit
      roughness = 1
      body = 0xffffff
      crown = 0x000000
      edge = (0x000000, edgeLine.bw)
    case "neon":
      light = .glowing
      roughness = 0.3
      body = 0x0b1219
      crown = SpatialPalette.technoKing
      edge = (king ? SpatialPalette.technoKing : SpatialPalette.technoTeam[team ?? "A"] ?? 0x2be4ff, edgeLine.neon)
    default:
      light = .lit
      roughness = 0.72
      body = look == "mars" ? marsWood : wood
      crown = crownGold
      bands = SpatialPalette.bands(set: set)
    }
    var sides = WoodPicture(width: pictureWidth, height: pictureHeight, fill: body)
    var top = WoodPicture(width: endSize, height: endSize, fill: body)
    let foot = WoodPicture(width: endSize, height: endSize, fill: body)
    for band in bands {
      sides.paint(band.rgb) { _, v in Double(v) >= band.lo && Double(v) <= band.hi }
      if band.hi >= 1 { top = WoodPicture(width: endSize, height: endSize, fill: band.rgb) }
    }
    // the eased ends' edges, and a line down the middle of each chamfer
    let ease = WoodShape.endEase / h
    var glowSides: WoodPicture? = nil, glowTop: WoodPicture? = nil
    if let edge {
      let line: (Float, Float) -> Bool = { u, v in
        let (on, d) = layout.fromCorner(u)
        return (on && d <= edge.width / 2) || v <= ease || v >= 1 - ease
      }
      if light == .glowing {
        // Techno: the wood dark, a faint glow over it, the edges lit
        var g = WoodPicture(width: pictureWidth, height: pictureHeight, fill: 0x071920)
        g.paint(edge.rgb, where: line)
        glowSides = g
        glowTop = WoodPicture(width: endSize, height: endSize, fill: 0x071920)
      } else {
        sides.paint(edge.rgb, where: line)
      }
    }
    if king {
      let depth = 1 - crownDepth / h
      let tooth: (Float, Float) -> Bool = { u, v in
        guard v >= depth else { return false }
        let (on, d) = layout.fromCorner(u)
        // from the corner's middle, past the chamfer and onto each face to crownReach
        // from the uncut corner
        return on || d <= layout.chamfer / 2 + (crownReach - layout.chamfer / Float(2).squareRoot())
      }
      let onTop: (Float, Float) -> Bool = { u, v in
        let reach = crownReach / w
        return (u <= reach || u >= 1 - reach) && (v <= reach || v >= 1 - reach)
      }
      if light == .glowing {
        glowSides?.paint(crown, where: tooth)
        glowTop?.paint(crown, where: onTop)
      } else {
        sides.paint(crown, where: tooth)
        top.paint(crown, where: onTop)
      }
    }
    return WoodPaint(
      light: light, roughness: roughness, sides: sides, top: top, foot: foot,
      glowSides: glowSides, glowTop: glowTop)
  }

  /// A baton's paint: plain wood in every set (Jamie, 2026-11-20), Techno's lit rings and
  /// Black & White's ink rings near each end. `nil` pictures: one colour, no texture.
  public static func baton(look: String, length: Float) -> (light: Light, roughness: Float, body: Int, rings: WoodPicture?, glow: WoodPicture?) {
    let ringAt: [Float] = [0.004, 0.03]   // from each end to a ring's middle (m)
    let ring: Float = 0.006
    func rings(_ base: Int, _ rgb: Int) -> WoodPicture {
      var p = WoodPicture(width: 4, height: pictureHeight, fill: base)
      p.paint(rgb) { _, v in
        let y = v * length
        return ringAt.contains { abs(y - $0) <= ring / 2 || abs(y - (length - $0)) <= ring / 2 }
      }
      return p
    }
    switch look {
    case "night": return (.unlit, 1, 0xc8d2da, nil, nil)
    case "bw": return (.unlit, 1, 0xffffff, rings(0xffffff, 0x000000), nil)
    case "neon": return (.glowing, 0.3, 0x0b1219, nil, rings(0x071920, 0x2be4ff))
    case "mars": return (.lit, 0.7, marsWood, nil, nil)
    default: return (.lit, 0.72, wood, nil, nil)
    }
  }
}
