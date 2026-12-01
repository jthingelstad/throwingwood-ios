import KubbRenderer
import RealityKit
import UIKit

/// Dots drawn in pitch metres. No collision shapes, so the pitch beneath
/// remains a target while the wood and flight are shown.
@MainActor final class DirectFlightGuide {
  let root = Entity()
  private let dots: [ModelEntity]
  private let contact: ModelEntity
  private var skinID: String?

  init() {
    let ink = UnlitMaterial(color: .white)
    let mesh = MeshResource.generateSphere(radius: 0.023)
    dots = (0..<24).map { _ in ModelEntity(mesh: mesh, materials: [ink]) }
    contact = ModelEntity(mesh: .generateCylinder(height: 0.014, radius: 0.09), materials: [ink])
    for dot in dots { root.addChild(dot) }
    root.addChild(contact)
    root.isEnabled = false
  }

  func update(_ points: [SIMD3<Float>], look: String?) {
    root.isEnabled = points.count >= 2
    guard root.isEnabled, let end = points.last else { return }
    let skin = SceneSkin.of(look)
    if skin.id != skinID {
      skinID = skin.id
      let paint = skin.mono ? skin.ink : skin.accent
      let ink = UnlitMaterial(color: UIColor(red: paint.r, green: paint.g, blue: paint.b, alpha: paint.a))
      for e in dots + [contact] { e.model?.materials = [ink] }
    }
    for (i, dot) in dots.enumerated() {
      dot.isEnabled = i < points.count - 1
      if dot.isEnabled { dot.position = points[i] }
    }
    contact.position = end
  }
}
