#if os(visionOS)
import CoreGraphics
import Foundation
import KubbEngine
import RealityKit
import UIKit

/// The pieces as RealityKit models, one for every place the headset shows them (the pitch,
/// the tabletop, life size, the Tournament's neighbours, the set inspector): each piece the
/// engine's one mesh (`WoodPiece`, from kubb-engine core/wood) with its paint as textures,
/// never a second solid laid over it. A model's long axis is its local y.
@MainActor public enum WoodModel {
  private static var meshes: [String: MeshResource] = [:]
  private static var materials: [String: [any RealityKit.Material]] = [:]

  /// A kubb, the king, a baton or a stake (1.13.8), painted for the scene `look` and kubb
  /// `set` (a stake takes the scene's stake tones whatever the set); `team` lights Techno's
  /// kubbs. Each call makes a new entity over shared meshes and materials.
  public static func make(kind: String, team: String?, set: String, look: String) -> ModelEntity {
    let key = "\(kind) \(set) \(look) \(team ?? "-")"
    if let mesh = meshes[kind], let paint = materials[key] { return entity(kind, mesh, paint) }
    guard let piece = try? WoodPiece.load(kind: kind, set: set, look: look, team: team) else {
      // the engine always has these models: a failure is a bug, drawn as a plain block
      let box: SIMD3<Float> = kind == "stake" ? [0.02, 0.15, 0.02] : kind == "baton" ? [0.044, 0.30, 0.044] : kind == "king" ? [0.09, 0.30, 0.09] : [0.07, 0.15, 0.07]
      return entity(kind, .generateBox(size: box), [SimpleMaterial(color: .brown, isMetallic: false)])
    }
    let mesh = meshes[kind] ?? makeMesh(piece)
    meshes[kind] = mesh
    let paint = materials[key] ?? makeMaterials(piece)
    materials[key] = paint
    return entity(kind, mesh, paint)
  }

  private static func entity(_ kind: String, _ mesh: MeshResource, _ paint: [any RealityKit.Material]) -> ModelEntity {
    let e = ModelEntity(mesh: mesh, materials: paint)
    e.name = kind
    return e
  }

  private static func makeMesh(_ piece: WoodPiece) -> MeshResource {
    let shape = piece.mesh
    var d = MeshDescriptor(name: piece.kind)
    d.positions = MeshBuffers.Positions(shape.positions)
    d.normals = MeshBuffers.Normals(shape.normals)
    d.textureCoordinates = MeshBuffers.TextureCoordinates(shape.uvs)
    d.primitives = .triangles(shape.indices)
    d.materials = .perFace(shape.parts)
    // a mesh the engine always makes; a failure here is a bug in its model
    return (try? MeshResource.generate(from: [d])) ?? .generateBox(size: 0.05)
  }

  /// One material per part, in the parts' order: the sides, then a block's top and foot.
  private static func makeMaterials(_ p: WoodPiece) -> [any RealityKit.Material] {
    [p.sides, p.top, p.foot].compactMap { $0 }.map { material(p.light, rough: p.roughness, picture: $0) }
  }

  private static func material(_ light: WoodPiece.Light, rough: Float, picture: WoodPicture) -> any RealityKit.Material {
    let texture = makeTexture(picture)
    switch light {
    case .unlit:
      // Camping, Black & White and Techno: the picture as it is (an emissive texture on a
      // lit material washed Techno's pieces white on visionOS 27)
      var m = UnlitMaterial(color: .white)
      if let texture { m.color = .init(tint: .white, texture: .init(texture)) }
      return m
    case .lit:
      var m = PhysicallyBasedMaterial()
      m.baseColor = texture.map { .init(tint: .white, texture: .init($0)) } ?? .init(tint: .white)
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
}
#endif
