import KubbEngine
import KubbRenderer
import RealityKit
import SwiftUI

/// A scene's set at true size: the king, a kubb, a baton and a corner stake. Pick one up,
/// turn it, bring it close; the numbers are the engine's own.
struct SetInspectorView: View {
  let scene: String
  @State private var pieces: [String: ModelEntity] = [:]
  @State private var specs: PieceSpecs?
  @State private var picked = "king"

  private static let kinds = ["stake", "kubb", "king", "baton"]

  var body: some View {
    let entry = SceneID.entry(scene)
    RealityView { content, attachments in
      let floor = ModelEntity(mesh: .generateBox(size: [0.78, 0.004, 0.36], cornerRadius: 0.002),
                              materials: [mat(SpatialPalette.ground(look: scene, surface: entry.surface).pitch)])
      floor.position = [0, -0.232, 0]
      content.add(floor)
      for (i, kind) in Self.kinds.enumerated() {
        let e = Wood.make(kind: kind, team: "A", set: entry.set, look: scene)
        e.name = kind
        let height: Float = kind == "king" ? 0.30 : kind == "baton" ? 0.044 : 0.15
        e.position = [-0.27 + Float(i) * 0.18, -0.23 + height / 2, 0]
        if kind == "baton" { e.orientation = simd_quatf(angle: .pi / 2, axis: [0, 0, 1]) }
        if e.components[CollisionComponent.self] == nil {
          e.components.set(CollisionComponent(shapes: [.generateBox(size: [0.05, 0.17, 0.05])]))
        }
        ManipulationComponent.configureEntity(e)
        e.components.set(InputTargetComponent())
        content.add(e)
        pieces[kind] = e
        if let label = attachments.entity(for: kind) {
          label.position = [e.position.x, -0.2 + (kind == "king" ? 0.34 : 0.2), 0.02]
          content.add(label)
        }
      }
    } attachments: {
      ForEach(Self.kinds, id: \.self) { kind in
        Attachment(id: kind) { label(kind) }
      }
    }
    .gesture(SpatialTapGesture().targetedToAnyEntity().onEnded { v in
      var e: Entity? = v.entity
      while let x = e, !Self.kinds.contains(x.name), let p = x.parent { e = p }
      if let n = e?.name, Self.kinds.contains(n) { picked = n }
    })
    .ornament(attachmentAnchor: .scene(.bottomFront), contentAlignment: .top) {
      details.padding(24).frame(width: 520).glassBackgroundEffect()
    }
    .task { specs = try? PieceSpecs.load() }
  }

  private func label(_ kind: String) -> some View {
    Text(kind == "stake" ? "Stake" : kind.capitalized)
      .font(.system(size: 22, weight: .bold, design: .rounded))
      .padding(.horizontal, 14).padding(.vertical, 6)
      .glassBackgroundEffect()
  }

  private func kind(_ k: String, _ s: PieceSpecs) -> PieceSpecs.Kind {
    switch k {
    case "king": s.king
    case "baton": s.baton
    case "stake": s.stake
    default: s.kubb
    }
  }

  @ViewBuilder private var details: some View {
    let entry = SceneID.entry(scene)
    VStack(alignment: .leading, spacing: 10) {
      Text("\(entry.name) · \(SpatialPalette.setName(entry.set)) set").font(.title.bold())
        .accessibilityIdentifier("set-title")
      if let s = specs {
        let k = kind(picked, s)
        Text(picked == "stake" ? "Corner stake" : picked.capitalized).font(.title2.weight(.semibold))
        Group {
          if picked == "stake" {
            Text(String(format: "%.0f mm tall above the ground, %.0f mm across", s.stakeHeight * 1000, s.stakeRadius * 2000))
            Text("Fixed: it never moves.")
          } else if k.shape == .capsule {
            Text(String(format: "%.0f mm long, %.0f mm across", k.length * 1000, k.radius * 2000))
            Text(String(format: "%.0f g", k.mass * 1000))
            Text(s.batonEnd ? String(format: "Flat ends, a %.0f mm rounded rim", s.batonRim * 1000) : "Rounded ends")
          } else {
            Text(String(format: "%.0f × %.0f × %.0f mm", k.hx * 2000, k.hy * 2000, k.hz * 2000))
            Text(String(format: "%.0f g", k.mass * 1000))
            if k.bevel > 0 { Text(String(format: "Long edges bevelled %.0f mm", k.bevel * 1000)) }
          }
        }
        .font(.title3.monospacedDigit())
        .accessibilityIdentifier("set-numbers")
        Text("From engine \(s.engineVersion) (\(s.tune) tune). Pinch a piece to pick it up, turn it, bring it close.")
          .font(.callout).foregroundStyle(.secondary)
      } else {
        ProgressView()
      }
    }
  }
}
