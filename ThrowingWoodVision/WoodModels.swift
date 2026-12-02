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
    let tooth = MeshResource.generateBox(size: [0.022, 0.03, 0.022])
    for (x, z) in [(-1, -1), (1, -1), (-1, 1), (1, 1)] as [(Float, Float)] {
      let t = ModelEntity(mesh: tooth, materials: [tint])
      t.position = [x * (w / 2 - 0.011), h / 2 + 0.015, z * (w / 2 - 0.011)]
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

/// The scenes' own sounds, made here: Techno's synth knock and the Court's thud on foam.
enum Synth {
  private static let rate = 44_100.0

  private static func buffer(seconds: Double, _ sample: (Double) -> Double) -> AVAudioPCMBuffer? {
    let n = AVAudioFrameCount(seconds * rate)
    guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1),
          let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n) else { return nil }
    b.frameLength = n
    let out = b.floatChannelData![0]
    for i in 0..<Int(n) { out[i] = Float(sample(Double(i) / rate)) }
    return b
  }

  /// A falling square-ish tone with a bright click: wood made of light.
  @MainActor static func techno() -> AudioBufferResource? {
    guard let b = buffer(seconds: 0.32, { t in
      let f = 880 * exp(-t * 7) + 140
      let phase = 2 * Double.pi * (880 / 7 * (1 - exp(-t * 7)) + 140 * t)
      let tone = tanh(3 * sin(phase)) * 0.45 + sin(phase * 2.01) * 0.15
      _ = f
      let click = t < 0.004 ? (1 - t / 0.004) * 0.6 : 0
      return (tone * exp(-t * 11) + click) * 0.8
    }) else { return nil }
    return try? AudioBufferResource(buffer: b, configuration: .init())
  }

  /// A low, dull knock: wood on a foam pad.
  @MainActor static func thud() -> AudioBufferResource? {
    var seed: UInt64 = 0x9E3779B97F4A7C15
    guard let b = buffer(seconds: 0.18, { t in
      seed = seed &* 6364136223846793005 &+ 1442695040888963407
      let noise = Double(Int64(bitPattern: seed >> 11)) / Double(1 << 52) - 1
      let body = sin(2 * Double.pi * (95 * t - 60 * t * t)) * exp(-t * 26)
      return (body * 0.9 + noise * 0.08 * exp(-t * 60)) * 0.9
    }) else { return nil }
    return try? AudioBufferResource(buffer: b, configuration: .init())
  }
}
