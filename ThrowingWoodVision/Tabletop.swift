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
  @GestureState private var pinching = false
  @Environment(\.scenePhase) private var phase

  var body: some View {
    RealityView { content, attachments in
      content.add(rig.base)
      rig.base.addChild(rig.table)
      rig.table.addChild(rig.stage.root)
      rig.base.addChild(rig.wood)
      for i in 0..<2 {
        if let e = attachments.entity(for: "end-\(i)") {
          e.components.set(BillboardComponent())
          rig.base.addChild(e)
          rig.ends.append(e)
        }
      }
      if let e = attachments.entity(for: "place") {
        e.components.set(BillboardComponent())
        rig.base.addChild(e)
        rig.placeButton = e
      }
      if let e = attachments.entity(for: "hud") {
        e.components.set(BillboardComponent())
        rig.base.addChild(e)
        rig.hud = e
      }
      rig.base.addChild(rig.backdrop)
    } update: { _, _ in
      let _ = game.revision
      rig.placeAttachments(game)
    } attachments: {
      ForEach(0..<2, id: \.self) { i in
        Attachment(id: "end-\(i)") { RaiseEndSlot(game: game, index: i) }
      }
      Attachment(id: "place") { PlaceKubbSlot(game: game) }
      Attachment(id: "hud") { TimedHud(game: game) }
    }
    .gesture(pinchGesture)
    .onChange(of: phase, initial: true) {
      rig.active = phase == .active
      // in the background a computed throw lands and is kept, and nothing stays held
      if phase != .active {
        rig.dropGrip(game: game)
        game.background()
      }
    }
    .onChange(of: pinching) {
      // a pinch the system took away (no onEnded, which may come after the state resets):
      // nothing is thrown, the charge stops
      guard !pinching else { return }
      DispatchQueue.main.async {
        guard let was = rig.pinch else { return }
        rig.pinch = nil
        if was == .wood { rig.dropGrip(game: game) }
        if was == .ground, game.charge != nil { game.cancelCharge() }
      }
    }
    .ornament(attachmentAnchor: .scene(.top), contentAlignment: .bottom) {
      CoachChip(game: game)
    }
    .ornament(attachmentAnchor: .scene(.bottomFront), contentAlignment: .top) {
      MatchPanel(game: game, place: .table, switchPlace: switchPlace, goHome: goHome,
                 turnTable: { rig.turn(by: $0) })
    }
    .task {
      await rig.stage.prepareSound()
      let clock = ContinuousClock()
      var last = clock.now
      while !Task.isCancelled {
        let now = clock.now
        let d = (now - last).components
        last = now
        let dt = min(0.05, Double(d.seconds) + Double(d.attoseconds) * 1e-18)
        if game.place == .table, rig.active {
          game.onCue = { [weak rig] cue, at in rig?.cue(cue, at: at) }
          game.tick(dt)
        }
        rig.stage.reduceMotion = reduceMotion
        rig.frame(game, dt: dt)
        try? await Task.sleep(for: .milliseconds(11))
      }
    }
    .accessibilityIdentifier("tabletop")
  }

  /// Pinch the wood at the near edge, pull it toward you, let go, and pinch anywhere on the
  /// solid mark; or pinch the pitch to aim there (and, with Throw by holding, to charge).
  private var pinchGesture: some Gesture {
    DragGesture(minimumDistance: 0)
      .targetedToAnyEntity()
      .updating($pinching) { _, state, _ in state = true }
      .onChanged { v in
        if rig.pinch == nil {
          if game.releasing {
            // the release, on the pinch's own time, anywhere in the volume; never an aim
            rig.pinch = .other
            game.tap(at: Game.uptime(of: v.time))
          } else if v.entity.components.has(WoodComponent.self) || v.entity.parent?.components.has(WoodComponent.self) == true {
            rig.pinch = .wood
          } else if let id = rig.stage.pieceID(of: v.entity) {
            // a look at a piece: aim at it (or pick it to raise, or select it to inspect),
            // and with Throw by holding the same pinch held charges the throw at it
            rig.tapped(piece: id, game: game)
            if game.holdToThrow, game.canThrow {
              rig.pinch = .ground
              game.beginCharge()
            } else {
              rig.pinch = .other
            }
          } else if v.entity === rig.stage.ground {
            rig.pinch = .ground
            game.aim(at: v.convert(v.startLocation3D, from: .local, to: rig.stage.root))
            if game.holdToThrow { game.beginCharge() }
          } else {
            rig.pinch = .other
          }
        }
        if rig.pinch == .wood {
          rig.drag(to: v.convert(v.location3D, from: .local, to: rig.base), time: Game.uptime(of: v.time), game: game)
        }
      }
      .onEnded { v in
        switch rig.pinch {
        case .wood?: rig.dragEnded(at: Game.uptime(of: v.time), game: game)
        case .ground?: if game.charge != nil { game.endCharge() }
        default: break
        }
        rig.pinch = nil
      }
  }
}

@MainActor final class TableRig {
  static let scale: Float = 0.075
  let stage = PitchStage(tabletop: true)
  /// The volume's own frame (metres), holding the table, the wood and the buttons.
  let base = Entity()
  /// The table: the pitch's frame, scaled and turned in the volume.
  let table = Entity()
  let wood = Entity()
  var ends: [Entity] = []
  var placeButton: Entity?
  /// The timed throw's heads-up display, at the table's near edge beside the wood.
  var hud: Entity?
  /// While the swing sweeps, an invisible catch filling the volume, so a pinch anywhere in
  /// it is the release (never in the way otherwise: it would cover the pitch).
  let backdrop = Entity()
  /// The scene is in the foreground: only then does the clock run.
  var active = true
  var pinch: LifeRig.Pinch?
  private var yaw: Float = 0
  private var woodKey = ""
  private var grip: (origin: SIMD3<Float>, aim: Float)?
  /// Where the wood was let go, while the swing sweeps.
  private var swingFrom: SIMD3<Float>?
  private var shownPieces: [SpatialPiece] = []
  private var moving: String?

  init() {
    table.scale = .init(repeating: Self.scale)
    table.position = [0, -0.2, 0]
    wood.components.set(WoodComponent())
    wood.components.set(InputTargetComponent())
    wood.components.set(HoverEffectComponent())
    backdrop.components.set(InputTargetComponent())
    backdrop.components.set(CollisionComponent(shapes: [.generateBox(size: [0.72, 0.42, 0.95])]))
    backdrop.isEnabled = false
  }

  func turn(by angle: Float) {
    yaw += angle
    table.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0])
  }

  func frame(_ game: Game, dt: Double) {
    if game.inspection == nil && yaw != 0 { yaw = 0; table.orientation = simd_quatf(angle: 0, axis: [0, 1, 0]) }
    let shown = game.shown()
    shownPieces = shown.pieces
    moving = shown.movingId
    guard let s = game.session else { return }
    stage.update(look: s.spatialLook, surface: s.spatialSurface, set: s.spatialSet, ground: s.spatialGround,
                 shown: shown, inspection: game.inspection, dt: dt)
    // the wood waits at the near edge, a little larger than the table's so a pinch finds it
    if !game.swinging { swingFrom = nil }
    backdrop.isEnabled = game.swinging
    wood.isEnabled = game.canThrow && !game.holdToThrow || grip != nil || swingFrom != nil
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
    let stance = s.spatialStanceSpot ?? [0, 0, 4]
    let rest = table.convert(position: stance + [0, 0, 0.9], to: base) + [0, 0.04, 0]
    if let from = swingFrom, let stroke = game.timed {
      // let go: the wood swings on from where it was let go, forward toward the pitch, by
      // the arm's travel since the let-go (`along` points back toward the person)
      let arm = stroke.arm(at: Game.now)
      let back = Float(SpatialPull.table.distance(forBack: -arm - stroke.back))
      let along = simd_quatf(angle: -aimYaw(game), axis: [0, 1, 0]).act([0, 0, 1])
      let rise = Float(SpatialPull.tablePull) * 0.5 * (1 - cos(Float(min(120, abs(arm))) * .pi / 180))
      wood.position = from + along * back + [0, rise, 0]
    } else if grip == nil {
      wood.position = rest
    }
    // the heads-up display stands at the near edge, beside the wood
    if let hud {
      hud.position = rest + [-0.16, 0.08, -0.02]
      hud.scale = .init(repeating: 0.3)
      hud.isEnabled = game.timed != nil || game.timedLast != nil
    }
  }

  func placeAttachments(_ game: Game) {
    let ends = game.session?.spatialRaiseEnds ?? []
    let points = RaiseButtons.apart(ends.map { table.convert(position: $0.point, to: base) }, minimum: 0.045)
    for (i, e) in self.ends.enumerated() {
      if let k = ends.firstIndex(where: { $0.index == i }) {
        e.isEnabled = true
        e.position = points[k] + [0, 0.05, 0]
        e.scale = .init(repeating: 0.6)
      } else { e.isEnabled = false }
    }
    if let b = placeButton {
      if let p = game.session?.spatialPunishment {
        b.isEnabled = true
        b.position = table.convert(position: p.point, to: base) + [0, 0.07, 0]
        b.scale = .init(repeating: 0.6)
      } else { b.isEnabled = false }
    }
  }

  private func aimYaw(_ game: Game) -> Float {
    guard let s = game.session, let m = s.spatialMarker, let t = s.spatialStanceSpot else { return 0 }
    let d = m - t
    return atan2(d.x, -d.z) + yaw
  }

  /// `at` in the volume (metres): the wood pulled toward the person or down is the pull.
  func drag(to at: SIMD3<Float>, time: TimeInterval, game: Game) {
    guard game.canThrow, !game.swinging else { return }
    if grip == nil {
      guard game.beginPull(.table, at: time) else { return }
      grip = (at, aimYaw(game))
    }
    guard let g = grip else { return }
    game.trackPull(.table, simd_quatf(angle: aimYaw(game), axis: [0, 1, 0]).act(at - g.origin))
    wood.position = at
  }

  /// The wood let go without a throw (a pinch the system cancelled).
  /// The grip let go with nothing thrown: a pull still held is dropped too, or the next
  /// pinch would find the old stroke and take nothing (Codex on PR 147).
  func dropGrip(game: Game) {
    guard grip != nil else { return }
    grip = nil
    swingFrom = nil
    if game.timed?.phase == .pull { game.cancelTimed() }
  }

  /// The drag let go at `time`: the swing starts, and the next pinch is the release.
  func dragEnded(at time: TimeInterval, game: Game) {
    guard grip != nil else { return }
    grip = nil
    game.letGo(at: time)
    if game.swinging { swingFrom = wood.position }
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
