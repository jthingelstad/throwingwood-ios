import Foundation
import KubbEngine
import simd

// The pieces as the headset draws them: each one block of wood with its paint a picture on
// that one surface, never a second solid laid over it (Jamie, 2026-12-04: "the king is one
// piece of wood and it might be painted"). The models are the engine's (kubb-engine
// core/wood, `kubbCall("wood.piece")`, since 1.13.5; Jamie, 2026-12-04: "the models
// themselves should be in the engine"): this file reads them, turns them into the spatial
// frame and fills the paint's pictures. Plain simd and bytes (no RealityKit), so they are
// checked in the Mac's package tests; `WoodModel` makes RealityKit models of them on
// visionOS.

/// A piece's mesh in the spatial frame (its long axis y): one vertex per corner of each
/// flat face, its normal and texture coordinate, triangles wound counter-clockwise seen
/// from outside, and each triangle's part: 0 the sides, 1 the top end, 2 the foot.
public struct WoodMesh: Sendable {
  public var positions: [SIMD3<Float>] = []
  public var normals: [SIMD3<Float>] = []
  public var uvs: [SIMD2<Float>] = []
  public var indices: [UInt32] = []
  public var parts: [UInt32] = []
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

  /// Paints the pixels whose middles fall in [u0, u1] x [v0, v1]; a rect thinner than a
  /// pixel still paints the pixel its middle lies in.
  mutating func paint(_ rgb: Int, u0: Float, u1: Float, v0: Float, v1: Float) {
    let c = Self.rgba(rgb)
    func span(_ a: Float, _ b: Float, _ n: Int) -> Range<Int> {
      var lo = Int((a * Float(n) - 0.5).rounded(.up)), hi = Int((b * Float(n) - 0.5).rounded(.down))
      if hi < lo { lo = min(max(Int((a + b) / 2 * Float(n)), 0), n - 1); hi = lo }
      return max(lo, 0)..<max(min(hi + 1, n), max(lo, 0))
    }
    // columns run along u; rows run down from v = 1
    for y in span(1 - v1, 1 - v0, height) {
      for x in span(u0, u1, width) {
        let i = (y * width + x) * 4
        pixels[i] = c[0]; pixels[i + 1] = c[1]; pixels[i + 2] = c[2]; pixels[i + 3] = c[3]
      }
    }
  }
}

/// A piece as the engine models it: its size, its mesh (in the spatial frame) and its
/// paint as pictures.
public struct WoodPiece: Sendable {
  public enum Light: String, Sendable { case lit, unlit }
  public let kind: String
  /// The engine's numbers (m): a block's `w`, `h`, `bevel`; a baton's `length`, `r`, `rim`.
  public let size: [String: Double]
  public let mesh: WoodMesh
  /// `lit` a wood material the scene shades; `unlit` the pictures' colours as they are
  /// (Camping's glowing pieces, Black & White, Techno's lit edges).
  public let light: Light
  public let roughness: Float
  public let sides: WoodPicture
  /// A block's two ends; nil for a baton (one part).
  public let top: WoodPicture?
  public let foot: WoodPicture?

  static let sideSize = (w: 256, h: 512), endSize = 64

  /// The engine's model of `kind` ("kubb", "king", "baton") painted for kubb `set`, scene
  /// `look` and (Techno's kubbs) `team`. Read from an engine of its own, never the
  /// player's session.
  public static func load(kind: String, set: String, look: String, team: String?) throws -> WoodPiece {
    var arg: [String: String] = ["kind": kind, "set": set, "look": look]
    if let team { arg["team"] = team }
    return try WoodPiece(json: Data(try WoodEngine.shared.call("wood.piece", arg).utf8))
  }

  init(json: Data) throws {
    let wire = try JSONDecoder().decode(Wire.self, from: json)
    kind = wire.kind
    size = wire.size
    // the engine's local frame has z along the piece; the spatial frame's long axis is y:
    // (x, y, z) -> (x, z, -y), as SpatialFrame turns a body, a turn, so the triangles keep
    // their winding
    func turn(_ a: [Double], _ i: Int) -> SIMD3<Float> {
      SIMD3(Float(a[3 * i]), Float(a[3 * i + 2]), Float(-a[3 * i + 1]))
    }
    var m = WoodMesh()
    let n = wire.mesh.positions.count / 3
    m.positions = (0..<n).map { turn(wire.mesh.positions, $0) }
    m.normals = (0..<n).map { simd_normalize(turn(wire.mesh.normals, $0)) }
    m.uvs = (0..<n).map { SIMD2(Float(wire.mesh.uvs[2 * $0]), Float(wire.mesh.uvs[2 * $0 + 1])) }
    m.indices = wire.mesh.indices.map { UInt32($0) }
    m.parts = wire.mesh.parts.map { UInt32($0) }
    mesh = m
    light = Light(rawValue: wire.paint.light) ?? .lit
    roughness = Float(wire.paint.roughness)
    sides = Self.picture(wire.paint.sides, width: kind == "baton" ? 4 : Self.sideSize.w, height: Self.sideSize.h)
    top = wire.paint.top.map { Self.picture($0, width: Self.endSize, height: Self.endSize) }
    foot = wire.paint.foot.map { Self.picture($0, width: Self.endSize, height: Self.endSize) }
  }

  static func picture(_ part: Wire.Part, width: Int, height: Int) -> WoodPicture {
    var p = WoodPicture(width: width, height: height, fill: part.base)
    for r in part.rects where r.count == 5 {
      p.paint(Int(r[4]), u0: Float(r[0]), u1: Float(r[1]), v0: Float(r[2]), v1: Float(r[3]))
    }
    return p
  }

  struct Wire: Decodable {
    struct Mesh: Decodable {
      let positions, normals, uvs: [Double]
      let indices, parts: [Int]
    }
    struct Part: Decodable {
      let base: Int
      let rects: [[Double]]
    }
    struct Paint: Decodable {
      let light: String
      let roughness: Double
      let sides: Part
      let top: Part?
      let foot: Part?
    }
    let kind: String
    let size: [String: Double]
    let mesh: Mesh
    let paint: Paint
  }
}

/// The engine the models are read from: one of its own (its own Lua state, the host's
/// tune, a practice so the tune's pieces are in force, as `PieceSpecs` reads them), made
/// on first use and kept, one call at a time.
final class WoodEngine: @unchecked Sendable {
  static let shared = WoodEngine()
  /// The oldest carried engine's (1.13 while the app carries it), for what only it still
  /// draws: a 2.0 host's Kid line (`PitchField`; engine 2.1.1 took Kid out). Nil when the
  /// app carries one engine.
  static let oldest: WoodEngine? = {
    let carried = EngineCatalog.bundled.carried
    guard carried.count > 1, let mm = carried.last else { return nil }
    return WoodEngine(minor: mm)
  }()
  private let lock = NSLock()
  private var engine: Engine?
  private let store: UserDefaults
  private let minor: String?

  /// `store` keeps the served look (ServedLook), given to the engine as it is made;
  /// `minor` names a carried engine (nil: the newest).
  init(store: UserDefaults = .standard, minor: String? = nil) {
    self.store = store
    self.minor = minor
  }

  func call(_ method: String, _ arg: [String: String]) throws -> String {
    lock.lock()
    defer { lock.unlock() }
    if engine == nil {
      let e = try minor.map { try Engine(minor: $0, appVersion: "wood") } ?? Engine(appVersion: "wood")
      _ = try e.call("new", json: #"{"mode":"practice"}"#)
      // the kept served look, before anything reads a colour: it holds for this launch
      ServedLook.adopt(e, store: store)
      engine = e
    }
    let data = try JSONSerialization.data(withJSONObject: arg, options: [.sortedKeys])
    return try engine!.call(method, json: String(decoding: data, as: UTF8.self))
  }
}
