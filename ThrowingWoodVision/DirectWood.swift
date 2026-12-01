import KubbRenderer
import RealityKit
import SwiftUI
import UIKit

/// A held piece and a short, stationary release guide in the player's frame.
/// Only the wood accepts input, so the guide never intercepts aiming.
@MainActor final class DirectWood {
  let root = Entity()
  let piece = ModelEntity()
  private let guide = ModelEntity()
  private let stop = ModelEntity()
  private var appearance: String?

  init() {
    piece.name = "Throwing wood"
    piece.components.set(InputTargetComponent())
    piece.components.set(HoverEffectComponent())
    root.addChild(piece)
    let ink = UnlitMaterial(color: .white)
    guide.model = ModelComponent(mesh: .generateBox(size: [0.003, 0.003, 0.14]), materials: [ink])
    stop.model = ModelComponent(mesh: .generateBox(size: [0.043, 0.003, 0.004]), materials: [ink])
    root.addChild(guide)
    root.addChild(stop)
  }

  func update(pitch: PitchSession?, offset: SIMD3<Float>, scale: Float,
              direct: Bool, armed: Bool, lean: Float, bend: Double, tabletop: Bool, visible: Bool) {
    root.isEnabled = visible
    root.scale = .init(repeating: scale)
    let kubb = pitch?.projectile == "kubb"
    let kind = kubb ? "kubb" : "baton"
    let look = pitch?.scene.look
    let key = kind + (look ?? "")
    if appearance != key {
      appearance = key
      let mesh: MeshResource = kubb ? .generateBox(size: [0.07, 0.15, 0.07], cornerRadius: 0.003)
                                    : .generateCylinder(height: 0.30, radius: 0.022)
      let skin = SceneSkin.of(look)
      let paint = skin.accent
      let ink = UnlitMaterial(color: UIColor(red: paint.r, green: paint.g, blue: paint.b, alpha: paint.a))
      let timber: any RealityKit.Material = skin.mono ? UnlitMaterial(color: .white)
        : SpatialPitch.woodMaterial(kind: kind, look: look)
      guide.model?.materials = [ink]
      stop.model?.materials = [ink]
      piece.model = ModelComponent(mesh: mesh, materials: [timber])
      piece.components.set(CollisionComponent(shapes: [.generateBox(size: [0.10, kubb ? 0.18 : 0.32, 0.10])]))
    }
    piece.position = offset / scale
    let rest: Float = kubb ? 0 : .pi / 3
    let base = simd_quatf(angle: armed ? (kubb ? 0 : -lean) : rest, axis: [0, 0, 1])
    let spin = Float(max(-60, min(60, bend))) * .pi / 180
    piece.orientation = base * simd_quatf(angle: armed && kubb ? spin : 0, axis: [0, 1, 0])
    guide.isEnabled = direct && armed
    stop.isEnabled = guide.isEnabled
    let angle: Float = tabletop ? .pi / 2 : 0
    let rotation = simd_quatf(angle: angle, axis: [1, 0, 0])
    guide.orientation = rotation
    stop.orientation = rotation
    guide.position = [0.085, 0, 0] + rotation.act([0, -0.030, 0])
    stop.position = [0.085, 0, 0] + rotation.act([0, -0.029, -0.035])
  }
}
