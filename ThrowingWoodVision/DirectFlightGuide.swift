import RealityKit
import UIKit

/// Dots drawn in pitch metres. No collision shapes, so the pitch beneath
/// remains a target while the wood and flight are shown.
@MainActor final class DirectFlightGuide {
  let root = Entity()
  private let dots: [ModelEntity]
  private let contact: ModelEntity

  init() {
    let ink = UnlitMaterial(color: UIColor(red: 1, green: 0.80, blue: 0.28, alpha: 1))
    let mesh = MeshResource.generateSphere(radius: 0.023)
    dots = (0..<24).map { _ in ModelEntity(mesh: mesh, materials: [ink]) }
    contact = ModelEntity(mesh: .generateCylinder(height: 0.014, radius: 0.09), materials: [ink])
    for dot in dots { root.addChild(dot) }
    root.addChild(contact)
    root.isEnabled = false
  }

  func update(_ points: [SIMD3<Float>]) {
    root.isEnabled = points.count >= 2
    guard root.isEnabled, let end = points.last else { return }
    for (i, dot) in dots.enumerated() {
      dot.isEnabled = i < points.count - 1
      if dot.isEnabled { dot.position = points[i] }
    }
    contact.position = end
  }
}
