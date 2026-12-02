import KubbEngine
import KubbRenderer
import RealityKit
import SwiftUI

/// The whole pitch on a table, for playing seated and for watching the computer's turn.
struct TabletopView: View {
  @Bindable var game: Game
  let switchPlace: () -> Void
  let goHome: () -> Void
  @State private var rig = TableRig()
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    RealityView { content, attachments in
      content.add(rig.table)
      rig.table.addChild(rig.stage.root)
      content.add(rig.wood)
      for i in 0..<2 {
        if let e = attachments.entity(for: "end-\(i)") {
          e.components.set(BillboardComponent())
          content.add(e)
          rig.ends.append(e)
        }
      }
      if let e = attachments.entity(for: "place") {
        e.components.set(BillboardComponent())
        content.add(e)
        rig.placeButton = e
      }
    } update: { _, _ in
      let _ = game.revision
      rig.placeAttachments(game)
    } attachments: {
      ForEach(0..<2, id: \.self) { i in
        Attachment(id: "end-\(i)") {
          if let end = game.session?.spatialRaiseEnds.first(where: { $0.index == i }), game.inspection == nil, game.replay == nil {
            RaiseEndButton(game: game, end: end)
          }
        }
      }
      Attachment(id: "place") {
        if let p = game.session?.spatialPunishment, game.inspection == nil {
          PlaceKubbButton(game: game, ok: p.ok)
        }
      }
    }
    .gesture(groundGesture)
    .gesture(woodGesture)
    .simultaneousGesture(pieceTap)
    .ornament(attachmentAnchor: .scene(.bottomFront), contentAlignment: .top) {
      MatchPanel(game: game, place: .table, switchPlace: switchPlace, goHome: goHome,
                 turnTable: { rig.turn(by: $0) })
    }
    .task {
      await rig.stage.prepareSound()
      if game.place == .table { game.onCue = { [weak rig] cue, at in rig?.cue(cue, at: at) } }
      let clock = ContinuousClock()
      var last = clock.now
      while !Task.isCancelled {
        let now = clock.now
        let d = (now - last).components
        last = now
        let dt = min(0.05, Double(d.seconds) + Double(d.attoseconds) * 1e-18)
        if game.place == .table { game.tick(dt) }
        rig.stage.reduceMotion = reduceMotion
        rig.frame(game, dt: dt)
        try? await Task.sleep(for: .milliseconds(11))
      }
    }
    .accessibilityIdentifier("tabletop")
  }

  private var groundGesture: some Gesture {
    DragGesture(minimumDistance: 0)
      .targetedToEntity(rig.stage.ground)
      .onChanged { v in
        guard !rig.aiming else { return }
        rig.aiming = true
        game.aim(at: v.convert(v.startLocation3D, from: .local, to: rig.stage.root))
        if game.holdToThrow { game.beginCharge() }
      }
      .onEnded { _ in
        rig.aiming = false
        if game.charge != nil { game.endCharge() }
      }
  }

  /// Pinch the wood at the near edge, pull it back, flick it forward and let go.
  private var woodGesture: some Gesture {
    DragGesture(minimumDistance: 0)
      .targetedToEntity(where: .has(WoodComponent.self))
      .onChanged { v in
        rig.drag(to: v.convert(v.location3D, from: .local, to: rig.table), time: v.time.timeIntervalSinceReferenceDate, game: game)
      }
      .onEnded { _ in rig.dragEnded(game: game) }
  }

  private var pieceTap: some Gesture {
    SpatialTapGesture()
      .targetedToAnyEntity()
      .onEnded { v in
        var e: Entity? = v.entity
        while let x = e, x.parent !== rig.stage.root, x.parent != nil { e = x.parent }
        guard let id = e?.name, !id.isEmpty, id != "ground" else { return }
        rig.tapped(piece: id, game: game)
      }
  }
}

@MainActor final class TableRig {
  static let scale: Float = 0.075
  let stage = PitchStage(tabletop: true)
  /// The table: the pitch's frame, scaled and turned in the volume.
  let table = Entity()
  let wood = Entity()
  var ends: [Entity] = []
  var placeButton: Entity?
  var aiming = false
  private var yaw: Float = 0
  private var woodKey = ""
  private var swing = SpatialSwing(mode: .pull, travel: SpatialSwing.tableTravel)
  private var grip: (origin: SIMD3<Float>, aim: Float)?
  private var shownPieces: [SpatialPiece] = []
  private var moving: String?

  init() {
    table.scale = .init(repeating: Self.scale)
    table.position = [0, -0.2, 0]
    wood.components.set(WoodComponent())
    wood.components.set(InputTargetComponent())
    wood.components.set(HoverEffectComponent())
  }

  func turn(by angle: Float) {
    yaw += angle
    table.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0])
  }

  func frame(_ game: Game, dt: Double) {
    if game.inspection == nil && yaw != 0 { yaw = 0; table.orientation = simd_quatf(angle: 0, axis: [0, 1, 0]) }
    let shown = game.shown(swing: grip == nil ? nil : swing)
    shownPieces = shown.pieces
    moving = shown.movingId
    guard let s = game.session else { return }
    stage.update(look: s.spatialLook, surface: s.spatialSurface, set: s.spatialSet, ground: s.spatialGround,
                 shown: shown, inspection: game.inspection, dt: dt)
    // the wood waits at the near edge, a little larger than the table's so a pinch finds it
    wood.isEnabled = game.canThrow && !game.holdToThrow || grip != nil
    let key = "\(game.throwsKubb)|\(s.spatialLook)|\(s.spatialSet)"
    if key != woodKey {
      woodKey = key
      wood.children.removeAll()
      let piece = Wood.make(kind: game.throwsKubb ? "kubb" : "baton", team: "A", set: s.spatialSet, look: s.spatialLook)
      piece.components.remove(InputTargetComponent.self)
      piece.scale = .init(repeating: 0.3)
      piece.orientation = simd_quatf(angle: game.throwsKubb ? 0 : .pi / 2, axis: [1, 0, 0])
      wood.addChild(piece)
      wood.components.set(CollisionComponent(shapes: [.generateBox(size: [0.06, 0.06, 0.11])]))
    }
    if grip == nil {
      let stance = s.spatialStanceSpot ?? [0, 0, 4]
      wood.position = table.convert(position: stance + [0, 0, 0.9], to: nil) + [0, 0.04, 0]
    }
  }

  func placeAttachments(_ game: Game) {
    let ends = game.session?.spatialRaiseEnds ?? []
    for (i, e) in self.ends.enumerated() {
      if let end = ends.first(where: { $0.index == i }) {
        e.isEnabled = true
        e.position = table.convert(position: end.point, to: nil) + [0, 0.05, 0]
        e.scale = .init(repeating: 0.6)
      } else { e.isEnabled = false }
    }
    if let b = placeButton {
      if let p = game.session?.spatialPunishment {
        b.isEnabled = true
        b.position = table.convert(position: p.point, to: nil) + [0, 0.07, 0]
        b.scale = .init(repeating: 0.6)
      } else { b.isEnabled = false }
    }
  }

  private func aimYaw(_ game: Game) -> Float {
    guard let s = game.session, let m = s.spatialMarker, let t = s.spatialStanceSpot else { return 0 }
    let d = m - t
    return atan2(d.x, -d.z) + yaw
  }

  /// `at` in the volume (metres).
  func drag(to at: SIMD3<Float>, time: Double, game: Game) {
    guard game.canThrow else { return }
    if grip == nil {
      grip = (at, aimYaw(game))
      swing = SpatialSwing(mode: .pull, travel: SpatialSwing.tableTravel)
      swing.start(at: time)
    }
    guard let g = grip else { return }
    let offset = simd_quatf(angle: g.aim, axis: [0, 1, 0]).act(at - g.origin)
    swing.record(offset, at: time)
    wood.position = at
  }

  func dragEnded(game: Game) {
    guard grip != nil else { return }
    defer { grip = nil; swing.cancel() }
    if let d = swing.delivery() {
      game.release(d)
    } else {
      game.hint = swing.armed ? "Flick it forward before you let go." : "Pull the wood back toward you, then flick it forward."
      game.bump()
    }
  }

  func tapped(piece id: String, game: Game) {
    if let i = game.inspection { i.selected = id; game.bump(); return }
    if game.session?.spatialLying.contains(where: { $0.id == id }) == true { game.pickLying(id); return }
    if game.session?.canAim == true, let p = shownPieces.first(where: { $0.id == id }) { game.aim(at: p.position) }
  }

  func cue(_ cue: PitchFeedback, at: SIMD3<Float>?) {
    let point = at ?? moving.flatMap { id in shownPieces.first { $0.id == id }?.position }
    stage.play(cue, at: point)
  }
}
