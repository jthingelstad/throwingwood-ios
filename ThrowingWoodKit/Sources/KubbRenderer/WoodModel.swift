#if os(visionOS)
import CoreGraphics
import Foundation
import KubbEngine
import RealityKit
import UIKit

/// The pieces as RealityKit models, one for every place the headset shows them (the pitch,
/// the tabletop, life size, the Tournament's neighbours, the set inspector): each piece one
/// mesh (`WoodShape`) with its paint as textures (`WoodPaint`), never a second solid laid
/// over it. A model's long axis is its local y.
@MainActor public enum WoodModel {
  /// The engine's pieces (`PieceSpecs`, the pointer tune's faithful pieces), or their
  /// numbers as engine 1.13 has them if the specs cannot be read.
  static let specs: (kubb: (w: Float, h: Float, bevel: Float), king: (w: Float, h: Float, bevel: Float),
                     baton: (length: Float, radius: Float, rim: Float)) = {
    guard let s = try? PieceSpecs.load() else {
      return ((0.07, 0.15, 0.007), (0.09, 0.30, 0.007), (0.30, 0.022, 0.007))
    }
    return ((Float(2 * s.kubb.hx), Float(2 * s.kubb.hz), Float(s.kubb.bevel)),
            (Float(2 * s.king.hx), Float(2 * s.king.hz), Float(s.king.bevel)),
            (Float(s.baton.length), Float(s.baton.radius), Float(s.baton.rim > 0 ? s.baton.rim : s.batonRim)))
  }()

  private static var meshes: [String: MeshResource] = [:]
  private static var materials: [String: [any RealityKit.Material]] = [:]

  /// A kubb, the king or a baton, painted for the scene `look` and kubb `set`; `team`
  /// lights Techno's kubbs. Each call makes a new entity over shared meshes and materials.
  public static func make(kind: String, team: String?, set: String, look: String) -> ModelEntity {
    let key = "\(kind) \(set) \(look) \(team ?? "-")"
    let mesh = meshes[kind] ?? makeMesh(kind)
    meshes[kind] = mesh
    let paint = materials[key] ?? makeMaterials(kind: kind, team: team, set: set, look: look)
    materials[key] = paint
    let e = ModelEntity(mesh: mesh, materials: paint)
    e.name = kind
    return e
  }

  private static func makeMesh(_ kind: String) -> MeshResource {
    let shape: WoodMesh
    switch kind {
    case "baton":
      shape = WoodShape.baton(length: specs.baton.length, radius: specs.baton.radius, rim: specs.baton.rim)
    case "king":
      shape = WoodShape.block(width: specs.king.w, height: specs.king.h, bevel: specs.king.bevel)
    default:
      shape = WoodShape.block(width: specs.kubb.w, height: specs.kubb.h, bevel: specs.kubb.bevel)
    }
    var d = MeshDescriptor(name: kind)
    d.positions = MeshBuffers.Positions(shape.positions)
    d.normals = MeshBuffers.Normals(shape.normals)
    d.textureCoordinates = MeshBuffers.TextureCoordinates(shape.uvs)
    d.primitives = .triangles(shape.indices)
    d.materials = .perFace(shape.parts)
    // a mesh the shape always makes; a failure here is a bug in WoodShape
    return try! MeshResource.generate(from: [d])
  }

  private static func makeMaterials(kind: String, team: String?, set: String, look: String) -> [any RealityKit.Material] {
    if kind == "baton" {
      let b = WoodPaint.baton(look: look, length: specs.baton.length)
      return [material(b.light, rough: b.roughness, rgb: b.body, picture: b.rings, glow: b.glow)]
    }
    let king = kind == "king"
    let size = king ? specs.king : specs.kubb
    let p = WoodPaint.block(king: king, team: team, set: set, look: look, width: size.w, height: size.h, bevel: size.bevel)
    return [
      material(p.light, rough: p.roughness, rgb: nil, picture: p.sides, glow: p.glowSides),
      material(p.light, rough: p.roughness, rgb: nil, picture: p.top, glow: p.glowTop),
      material(p.light, rough: p.roughness, rgb: nil, picture: p.foot, glow: nil),
    ]
  }

  private static func material(
    _ light: WoodPaint.Light, rough: Float, rgb: Int?, picture: WoodPicture?, glow: WoodPicture?
  ) -> any RealityKit.Material {
    let tint = rgb.map { uiColor($0) } ?? .white
    let texture = picture.flatMap(makeTexture)
    switch light {
    case .unlit:
      var m = UnlitMaterial(color: tint)
      if let texture { m.color = .init(tint: .white, texture: .init(texture)) }
      return m
    case .glowing:
      // Techno: the glow picture (the dark wood with its edges lit) shown as it is. An
      // emissive texture on a lit material washed the whole piece white on visionOS 27.
      if let g = glow.flatMap(makeTexture) {
        var m = UnlitMaterial(color: .white)
        m.color = .init(tint: .white, texture: .init(g))
        return m
      }
      var m = UnlitMaterial(color: tint)
      if let texture { m.color = .init(tint: .white, texture: .init(texture)) }
      return m
    case .lit:
      var m = PhysicallyBasedMaterial()
      m.baseColor = texture.map { .init(tint: .white, texture: .init($0)) } ?? .init(tint: tint)
      m.roughness = .init(floatLiteral: rough)
      m.metallic = .init(floatLiteral: 0)
      return m
    }
  }

  private static func makeTexture(_ p: WoodPicture) -> TextureResource? {
    guard
      let data = CFDataCreate(nil, p.pixels, p.pixels.count),
      let provider = CGDataProvider(data: data),
      let image = CGImage(
        width: p.width, height: p.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: p.width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
        provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    else { return nil }
    var options = TextureResource.CreateOptions(semantic: .color)
    options.mipmapsMode = .allocateAndGenerateAll
    return try? TextureResource(image: image, options: options)
  }

  private static func uiColor(_ rgb: Int) -> UIColor {
    UIColor(red: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: 1)
  }
}
#endif
