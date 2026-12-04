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
    case "stake": return stake(look: look)
    default: return piece(kind, team: team, set: set, look: look)
    }
  }

  /// A kubb, the king or a baton: one block of wood with its paint as a picture on it
  /// (`WoodModel`, shared with the Tournament's neighbours), and a generous hit box for
  /// the hand.
  private static func piece(_ kind: String, team: String?, set: String, look: String) -> ModelEntity {
    let e = WoodModel.make(kind: kind, team: team, set: set, look: look)
    let hit: SIMD3<Float> = switch kind {
    case "baton": [0.07, 0.32, 0.07]
    case "king": [0.12, 0.32, 0.12]
    default: [0.10, 0.17, 0.10]
    }
    e.components.set(CollisionComponent(shapes: [.generateBox(size: hit)]))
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
