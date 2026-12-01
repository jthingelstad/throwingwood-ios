#if os(visionOS)
import RealityKit
import UIKit

/// Scenery in the pitch's fixed Team A frame. The open baselines and gaps in
/// the tree line keep the throwing lane and the player's room visible.
@MainActor enum SpatialCamping {
  static func clearing() throws -> Entity {
    let clearing = Entity()
    clearing.name = "Camping clearing"

    let pine = Entity()
    let bark = SimpleMaterial(color: UIColor(cgColor: color(0x53392d)), roughness: 1, isMetallic: false)
    let trunk = ModelEntity(mesh: .generateCylinder(height: 1.4, radius: 0.14), materials: [bark])
    trunk.position.y = 0.7
    pine.addChild(trunk)
    // Drooping branch tips alternate with short inner branches around each whorl.
    // The whole crown shares one mesh across all the trees in the clearing.
    var vertices: [SIMD3<Float>] = []
    var indices: [UInt32] = []
    var faces: [UInt32] = []
    let tiers: [(base: Float, radius: Float, height: Float)] = [
      (0.48, 1.08, 1.98), (1.10, 0.95, 1.88), (1.79, 0.76, 1.60),
      (2.43, 0.54, 1.32), (3.00, 0.33, 1.07)
    ]
    for (tier, shape) in tiers.enumerated() {
      let start = UInt32(vertices.count)
      vertices.append([0, shape.base + shape.height, 0])
      for i in 0..<24 {
        let angle = Float(i) * .pi / 12 + Float(tier) * 0.36
        let tip = i.isMultiple(of: 2)
        let radius = shape.radius * (tip ? 0.94 + 0.08 * sin(angle * 5) : 0.57)
        let height = shape.base + (tip ? 0.08 * cos(angle * 3) : 0.30)
        vertices.append([cos(angle) * radius, height, sin(angle) * radius])
      }
      for i in 0..<24 {
        indices.append(contentsOf: [start, start + 1 + UInt32((i + 1) % 24), start + 1 + UInt32(i)])
        faces.append(UInt32((tier + i % 2) / 2))
      }
    }
    var mesh = MeshDescriptor(name: "Pine boughs")
    mesh.positions = MeshBuffer(vertices)
    mesh.primitives = .triangles(indices)
    mesh.materials = .perFace(faces)
    let needles = [0x163832, 0x21473c, 0x335447].map {
      SimpleMaterial(color: UIColor(cgColor: color($0)), roughness: 1, isMetallic: false)
    }
    pine.addChild(ModelEntity(mesh: try .generate(from: [mesh]), materials: needles))
    let trees: [(x: Float, z: Float, scale: Float)] = [
      (-5.9, -2.1, 0.95), (-7.6, -4.3, 1.14), (-5.2, -6.6, 0.92), (-3.8, -8.1, 1.12),
      (3.6, -8.8, 0.99), (5.6, -7.5, 1.22), (6.9, -4.7, 0.85), (6.6, 1.4, 1.02),
      (5.4, 6.7, 1.12), (3.8, 8.8, 0.88), (-3.6, 8.2, 1.06), (-6.2, 5.8, 1.23)
    ]
    for tree in trees {
      let instance = pine.clone(recursive: true)
      instance.position = [tree.x, 0, tree.z]
      instance.scale = .init(repeating: tree.scale)
      clearing.addChild(instance)
    }

    let moon = ModelEntity(mesh: .generateSphere(radius: 0.42),
                           materials: [UnlitMaterial(color: UIColor(cgColor: color(0xfff4d8)))])
    moon.name = "Full moon"
    moon.position = [-2.1, 6.4, -13]
    clearing.addChild(moon)

    let fire = Entity()
    fire.name = "Campfire"
    fire.position = [-3.8, 0, 0]
    clearing.addChild(fire)
    let log = ModelEntity(mesh: .generateCylinder(height: 0.62, radius: 0.075), materials: [bark])
    for (y, angle): (Float, Float) in [(0.08, -0.48), (0.15, 0.62)] {
      let piece = log.clone(recursive: false)
      piece.position.y = y
      piece.orientation = simd_quatf(angle: angle, axis: [0, 1, 0]) * simd_quatf(angle: .pi / 2, axis: [0, 0, 1])
      fire.addChild(piece)
    }
    let flames: [(x: Float, z: Float, h: Float, r: Float, tilt: Float, tint: Int)] = [
      (-0.08, 0.02, 0.55, 0.15, 0.16, 0xff782f), (0.10, -0.04, 0.43, 0.13, -0.22, 0xffa53b),
      (0, 0.08, 0.36, 0.10, 0.08, 0xffdd85)
    ]
    for flame in flames {
      let tongue = ModelEntity(mesh: .generateCone(height: flame.h, radius: flame.r),
                               materials: [UnlitMaterial(color: UIColor(cgColor: color(flame.tint)))])
      tongue.position = [flame.x, 0.13 + flame.h / 2, flame.z]
      tongue.orientation = simd_quatf(angle: flame.tilt, axis: [0, 0, 1])
      fire.addChild(tongue)
    }
    let light = PointLight()
    light.light.color = UIColor(cgColor: color(0xffb373))
    light.light.intensity = 760
    light.light.attenuationRadius = 6
    light.position.y = 0.85
    fire.addChild(light)
    return clearing
  }
}

/// Draw a bounded sample of the same recorded stardust as the flat renderer.
/// The session supplies positions, contact bursts, age and Reduce Motion.
@MainActor final class SpatialStardust {
  let root = Entity()
  private let mesh = MeshResource.generateSphere(radius: 1)
  private var sparks: [ModelEntity] = []
  private var colors: [Int] = []
  private var materials: [Int: UnlitMaterial] = [:]

  func update(_ dust: Stardust?, turned: Bool) {
    let particles = dust?.live ?? []
    let count = min(particles.count, 48)
    while sparks.count < count {
      let spark = ModelEntity(mesh: mesh)
      sparks.append(spark)
      colors.append(-1)
      root.addChild(spark)
    }
    for (i, spark) in sparks.enumerated() {
      spark.isEnabled = i < count
      guard i < count, let dust else { continue }
      let p = particles[i * particles.count / count]
      let tint = dust.cfg.colors[p.col]
      if colors[i] != tint {
        let material = materials[tint] ?? UnlitMaterial(color: UIColor(cgColor: color(tint)))
        materials[tint] = material
        spark.model?.materials = [material]
        colors[i] = tint
      }
      spark.position = [Float(turned ? -p.x : p.x), Float(p.z), Float(turned ? p.y - 4 : 4 - p.y)]
      spark.scale = .init(repeating: Float(p.size * (1 - p.age / p.life)))
    }
  }
}
#endif
