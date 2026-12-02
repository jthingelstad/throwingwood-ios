import AVFoundation
import KubbEngine
import KubbRenderer
import RealityKit
import UIKit

/// The pieces as RealityKit models: the engine's sizes, each scene's paint. A model's long
/// axis is its local y (the spatial frame's up for a standing piece).
@MainActor enum Wood {
  static func make(kind: String, team: String?, set: String, look: String) -> ModelEntity {
    switch kind {
    case "baton": return baton(look: look, team: team)
    case "stake": return stake(look: look)
    default: return block(king: kind == "king", team: team, set: set, look: look)
    }
  }

  private static func timber(_ look: String) -> any RealityKit.Material {
    switch look {
    case "night": return UnlitMaterial(color: color(0xc8d2da))
    case "bw": return UnlitMaterial(color: .white)
    case "neon":
      var m = PhysicallyBasedMaterial()
      m.baseColor = .init(tint: color(0x0b1219))
      m.emissiveColor = .init(color: color(0x0c2a36))
      m.emissiveIntensity = 0.6
      m.roughness = 0.3
      m.metallic = 0.6
      return m
    case "mars": return mat(0xe2c9a0, rough: 0.7)
    default: return mat(0xdcb47e, rough: 0.72)
    }
  }

  private static func block(king: Bool, team: String?, set: String, look: String) -> ModelEntity {
    let w: Float = king ? 0.09 : 0.07, h: Float = king ? 0.30 : 0.15
    let body: any RealityKit.Material
    if look == "night" {
      let g = SpatialPalette.campingGlow
      body = UnlitMaterial(color: color(king ? g.king : g.kubb))
    } else {
      body = timber(look)
    }
    let e = ModelEntity(mesh: .generateBox(size: [w, h, w], cornerRadius: 0.004), materials: [body])
    e.components.set(CollisionComponent(shapes: [.generateBox(size: [w + 0.03, h + 0.02, w + 0.03])]))
    // the set's painted bands (Classic is plain wood)
    if look != "neon" && look != "bw" && look != "night" {
      for band in SpatialPalette.bands(set: set) {
        let stripe = ModelEntity(mesh: .generateBox(size: [w + 0.0015, Float(band.hi - band.lo) * h, w + 0.0015]),
                                 materials: [mat(band.rgb, rough: 0.6)])
        stripe.position.y = Float((band.lo + band.hi) / 2 - 0.5) * h
        e.addChild(stripe)
      }
    }
    if king { crown(on: e, width: w, height: h, look: look) }
    switch look {
    case "neon":
      let lit = king ? SpatialPalette.technoKing : SpatialPalette.technoTeam[team ?? "A"] ?? 0x2be4ff
      edges(on: e, size: [w, h, w], thickness: 0.004, material: UnlitMaterial(color: color(lit)))
    case "bw":
      edges(on: e, size: [w, h, w], thickness: 0.003, material: UnlitMaterial(color: .black))
    default: break
    }
    return e
  }

  private static func crown(on e: ModelEntity, width w: Float, height h: Float, look: String) {
    let tint: any RealityKit.Material
    switch look {
    case "neon": tint = UnlitMaterial(color: color(SpatialPalette.technoKing))
    case "bw": tint = UnlitMaterial(color: .black)
    case "night": tint = UnlitMaterial(color: color(0xfff0b0))
    default: tint = mat(0xc9a227, rough: 0.4)
    }
    // cut into the top of the engine's 30 cm, never on top of it (SpatialPalette.Crown)
    typealias Crown = SpatialPalette.Crown
    let tooth = MeshResource.generateBox(size: [Crown.tooth, Crown.toothHeight, Crown.tooth])
    let across = Crown.toothX(width: w)
    for (x, z) in [(-1, -1), (1, -1), (-1, 1), (1, 1)] as [(Float, Float)] {
      let t = ModelEntity(mesh: tooth, materials: [tint])
      t.position = [x * across, Crown.toothY(height: h), z * across]
      e.addChild(t)
    }
  }

  private static func baton(look: String, team: String?) -> ModelEntity {
    let e = ModelEntity(mesh: .generateCylinder(height: 0.30, radius: 0.022), materials: [timber(look)])
    e.components.set(CollisionComponent(shapes: [.generateBox(size: [0.07, 0.32, 0.07])]))
    if look == "neon" || look == "bw" {
      let ring = MeshResource.generateCylinder(height: 0.006, radius: 0.0228)
      let m: any RealityKit.Material = look == "neon" ? UnlitMaterial(color: color(0x2be4ff)) : UnlitMaterial(color: .black)
      for y: Float in [-0.147, -0.12, 0.12, 0.147] {
        let r = ModelEntity(mesh: ring, materials: [m])
        r.position.y = y
        e.addChild(r)
      }
    }
    return e
  }

  private static func stake(look: String) -> ModelEntity {
    let tint: any RealityKit.Material
    switch look {
    case "neon": tint = UnlitMaterial(color: color(0xe9fbff))
    case "night": tint = UnlitMaterial(color: color(SpatialPalette.campingGlow.stake))
    case "bw": tint = UnlitMaterial(color: .black)
    default: tint = mat(0xe9e4d8, rough: 0.6)
    }
    return ModelEntity(mesh: .generateCylinder(height: 0.15, radius: 0.0095), materials: [tint])
  }

  /// Twelve thin bars along a box's edges.
  static func edges(on e: Entity, size s: SIMD3<Float>, thickness t: Float, material: any RealityKit.Material) {
    let h = s / 2
    for (axis, len) in [(0, s.x), (1, s.y), (2, s.z)] {
      var size = SIMD3<Float>(repeating: t)
      size[axis] = len + t
      let mesh = MeshResource.generateBox(size: size)
      for a: Float in [-1, 1] {
        for b: Float in [-1, 1] {
          var p = SIMD3<Float>.zero
          let others = [0, 1, 2].filter { $0 != axis }
          p[others[0]] = a * h[others[0]]
          p[others[1]] = b * h[others[1]]
          let bar = ModelEntity(mesh: mesh, materials: [material])
          bar.position = p
          e.addChild(bar)
        }
      }
    }
  }

  /// A piece's collision shape as the engine has it (its own numbers): a box with its long
  /// edges bevelled (drawn as a rounded box of the bevel's size), or the baton's capsule.
  static func collisionShape(_ kind: String, specs: PieceSpecs) -> ModelEntity {
    let tint = UnlitMaterial(color: UIColor.systemTeal.withAlphaComponent(0.42))
    let e: ModelEntity
    switch kind {
    case "baton":
      let k = specs.baton
      e = ModelEntity(mesh: .generateCylinder(height: Float(2 * k.halfLength), radius: Float(k.radius) + 0.001), materials: [tint])
      if !specs.batonEnd {
        for y in [-1, 1] as [Float] {
          let cap = ModelEntity(mesh: .generateSphere(radius: Float(k.radius) + 0.001), materials: [tint])
          cap.position.y = y * Float(k.halfLength)
          e.addChild(cap)
        }
      } else {
        e.model = ModelComponent(mesh: .generateCylinder(height: Float(k.length), radius: Float(k.radius) + 0.001), materials: [tint])
      }
    case "stake":
      e = ModelEntity(mesh: .generateCylinder(height: Float(specs.stakeHeight), radius: Float(specs.stakeRadius) + 0.001), materials: [tint])
    default:
      let k = kind == "king" ? specs.king : specs.kubb
      let size = SIMD3<Float>(Float(2 * k.hx), Float(2 * k.hz), Float(2 * k.hy)) + 0.002
      e = ModelEntity(mesh: .generateBox(size: size, cornerRadius: Float(k.bevel)), materials: [tint])
      edges(on: e, size: size, thickness: 0.0015, material: UnlitMaterial(color: .systemTeal))
    }
    return e
  }
}

/// The kit's scene sounds (SceneSounds: mono samples at its rate) as RealityKit buffers.
enum Synth {
  @MainActor static func resource(_ samples: [Float]) -> AudioBufferResource? {
    guard !samples.isEmpty,
          let format = AVAudioFormat(standardFormatWithSampleRate: SceneSounds.rate, channels: 1),
          let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return nil }
    b.frameLength = AVAudioFrameCount(samples.count)
    samples.withUnsafeBufferPointer { b.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count) }
    return try? AudioBufferResource(buffer: b, configuration: .init())
  }
}
