#if os(visionOS)
import KubbEngine
import KubbPitch
import RealityKit
import UIKit

/// A tabletop in pitch metres. x runs across the pitch, up is height, and Team A
/// throws toward -z. Changing ends turns the incoming poses into that fixed frame.
@MainActor public final class SpatialPitch {
  public let root = Entity()
  private let earth = ModelEntity()
  private let soundSource = Entity()
  private var knocks: [AudioFileResource] = []
  private let marker = ModelEntity(
    mesh: .generateCylinder(height: 0.012, radius: 0.13),
    materials: [SimpleMaterial(color: .systemYellow, isMetallic: false)])
  private var wood: [String: ModelEntity] = [:]
  private var ground: PitchGround?
  private var surface: Surface?
  private var look: String?
  private var set: String?
  private let fixtures = Entity()
  private var footprints: [ModelEntity] = []

  private let fullSize: Bool
  private var clearing: Entity?
  private(set) var tournament: SpatialTournament?
  private var stardust: SpatialStardust?

  public init(fullSize: Bool = false) {
    self.fullSize = fullSize
    root.addChild(soundSource)
    root.addChild(earth)
    root.addChild(marker)
    root.addChild(fixtures)
    earth.name = "Pitch"
    earth.components.set(InputTargetComponent())
    earth.components.set(CollisionComponent(shapes: [.generateBox(size: [5.4, 0.15, 8.4])]))
  }

  public func prepareSound() async throws {
    guard knocks.isEmpty else { return }
    var loaded: [AudioFileResource] = []
    for i in 1...9 {
      guard let url = Bundle.module.url(forResource: "knock-\(i)", withExtension: "wav", subdirectory: "Sounds") else {
        throw CocoaError(.fileNoSuchFile)
      }
      loaded.append(try await AudioFileResource(contentsOf: url))
    }
    knocks = loaded
  }

  public func feedback(_ cue: PitchFeedback, scene: PitchScene) {
    // the spatial pitch knocks in wood only; a floor's own voice (`.land`) is the phone's
    guard let sound = cue.sound, let take = knocks.randomElement() else { return }
    if case .land = sound { return }
    tournament?.stopSounds()
    if let position = scene.projectileCentre {
      soundSource.position = worldPosition(position, turned: scene.neighboursTurned)
    }
    let controller = soundSource.playAudio(take)
    if case .knock(let gain) = sound { controller.gain = 20 * log10(max(0.001, gain)) }
  }

  private func worldPosition(_ p: V3, turned: Bool) -> SIMD3<Float> {
    [Float(turned ? -p.x : p.x), Float(p.z), Float(turned ? p.y-4 : 4-p.y)]
  }

  public func update(_ scene: PitchScene, effects: SceneEffects? = nil) throws {
    let changedLook = look != scene.look
    if changedLook {
      closeTournament()
      clearing?.removeFromParent()
      clearing = nil
      stardust?.root.removeFromParent()
      stardust = nil
      if scene.look == "night" {
        if fullSize {
          let forest = try SpatialCamping.clearing()
          root.addChild(forest)
          clearing = forest
        }
        let dust = SpatialStardust()
        root.addChild(dust.root)
        stardust = dust
      }
    }
    stardust?.update(effects?.dust, turned: scene.neighboursTurned)
    if ground !== scene.terrain || surface != scene.surface || look != scene.look {
      try rebuildGround(scene)
      fixtures.children.removeAll()
      for box in scene.terrain?.obstacles ?? [] {
        let size = SIMD3<Float>(Float(2 * box.hx), Float(2 * box.hz), Float(2 * box.hy))
        let entity = ModelEntity(mesh: .generateBox(size: size),
                                 materials: [SimpleMaterial(color: .systemGray, isMetallic: false)])
        entity.name = box.id
        entity.position = worldPosition(V3(box.x, box.y, box.z), turned: false)
        fixtures.addChild(entity)
      }
      surface = scene.surface
      look = scene.look
      ground = scene.terrain
    }
    if set != scene.set || changedLook {
      for entity in wood.values { entity.removeFromParent() }
      wood.removeAll()
      set = scene.set
    }
    let turned = scene.neighboursTurned
    let turn = simd_quatf(angle: turned ? .pi : 0, axis: [0, 1, 0])
    let ids = Set(scene.items.map(\.id))
    for id in wood.keys where !ids.contains(id) {
      wood.removeValue(forKey: id)?.removeFromParent()
    }
    for item in scene.items {
      let entity = wood[item.id] ?? addWood(item, set: scene.set)
      let x = turned ? -item.x : item.x
      let y = turned ? 8 - item.y : item.y
      let height = (item.aboveGround ?? (item.kind == "stake")) ? ground?.height(x: x, y: y) ?? 0 : 0
      entity.position = worldPosition(V3(item.x, item.y, height + item.z), turned: turned)
      entity.orientation = turn * simd_quatf(ix: Float(item.qx), iy: Float(item.qz), iz: Float(-item.qy), r: Float(item.qw))
    }
    let marks = scene.footprints ?? []
    while footprints.count < marks.count {
      let entity = ModelEntity(mesh: .generateCylinder(height: 0.008, radius: 0.07))
      root.addChild(entity)
      footprints.append(entity)
    }
    for (index, entity) in footprints.enumerated() {
      entity.isEnabled = index < marks.count
      guard entity.isEnabled else { continue }
      let mark = marks[index]
      let height = scene.terrain?.height(mark.x, mark.y, turned: turned) ?? 0
      entity.position = worldPosition(V3(mark.x, mark.y, height + 0.012), turned: turned)
      let color: UIColor = mark.allowed == false ? .systemGray : (index == 0 ? .systemBlue : .systemOrange)
      entity.model?.materials = [SimpleMaterial(color: color, isMetallic: false)]
    }
    marker.isEnabled = scene.marker != nil && scene.marker?.shown != false
    if let m = scene.marker {
      let x = turned ? -m.x : m.x, y = turned ? 8-m.y : m.y
      marker.position = [Float(x), Float(ground?.height(x: x, y: y) ?? 0) + 0.009, Float(4-y)]
    }
  }

  private func addWood(_ item: Piece, set: String) -> ModelEntity {
    let entity = Self.makeWood(item, set: set, look: look)
    root.addChild(entity)
    wood[item.id] = entity
    return entity
  }

  static func makeWood(_ item: Piece, set: String, look: String?) -> ModelEntity {
    let mesh: MeshResource
    switch item.kind {
    case "baton": mesh = .generateCylinder(height: 0.30, radius: 0.022)
    case "king": mesh = .generateBox(size: [0.09, 0.30, 0.09], cornerRadius: 0.004)
    case "stake": mesh = .generateCylinder(height: 0.15, radius: 0.01)
    default: mesh = .generateBox(size: [0.07, 0.15, 0.07], cornerRadius: Float(item.chamfer ?? 0.003))
    }
    let entity = ModelEntity(mesh: mesh, materials: [Self.woodMaterial(kind: item.kind, look: look)])
    if item.kind == "king" || item.kind == "kubb" {
      let king = item.kind == "king"
      let width: Float = king ? 0.091 : 0.071
      let bands = Paint(set)?.bands ?? [(lo: 0.77, hi: 0.92, rgb: king ? 0xb22d26 : 0x194f7a)]
      let height: Float = king ? 0.30 : 0.15
      for band in bands {
        let tint = UIColor(cgColor: color(band.rgb))
        let mesh = MeshResource.generateBox(size: [width, Float(band.hi - band.lo) * height, width])
        let stripe = ModelEntity(mesh: mesh, materials: [SimpleMaterial(color: tint, isMetallic: false)])
        stripe.position.y = Float((band.lo + band.hi) / 2 - 0.5) * height
        entity.addChild(stripe)
      }
    }
    entity.name = item.id
    return entity
  }

  public func tickTournament(session: PitchSession, dt: Double) {
    guard fullSize, session.scene.look == "tournament" else { closeTournament(); return }
    if tournament == nil {
      let field = SpatialTournament()
      root.addChild(field.root)
      tournament = field
    }
    tournament?.tick(session: session, dt: dt) { source, sound in
      if let take = knocks.randomElement() { tournament?.play(on: source, sound: sound, take: take) }
    }
  }

  public func closeTournament() {
    tournament?.close()
    tournament = nil
  }

  public static func woodMaterial(kind: String, look: String?) -> any Material {
    if look == "night" && kind != "baton" {
      let rgb = kind == "king" ? Night.halo.king : (kind == "stake" ? Night.halo.stake : Night.halo.kubb)
      return UnlitMaterial(color: UIColor(cgColor: color(rgb)))
    }
    let timber = look == "night" ? UIColor(cgColor: color(0xc8d2da)) : UIColor(red: 0.87, green: 0.67, blue: 0.41, alpha: 1)
    return SimpleMaterial(color: timber, isMetallic: false)
  }

  private func rebuildGround(_ scene: PitchScene) throws {
    let ground = scene.terrain
    var vertices: [SIMD3<Float>] = []
    var indices: [UInt32] = []
    var strips: [UInt32] = []
    let columns = 55, rows = 85
    for row in 0..<rows {
      for column in 0..<columns {
        let x = Double(column) * 0.1 - 2.7, y = Double(row) * 0.1 - 0.2
        vertices.append([Float(x), Float(ground?.height(x: x, y: y) ?? 0), Float(4-y)])
        if column + 1 < columns && row + 1 < rows {
          let a = UInt32(row * columns + column), b = a + UInt32(columns)
          indices.append(contentsOf: [a, a+1, b, b, a+1, b+1])
          let margin = column < 2 || column >= columns-3 || row < 2 || row >= rows-3
          let strip: UInt32 = margin ? 2 : UInt32((row / 10) % 2)
          strips.append(contentsOf: [strip, strip])
        }
      }
    }
    if fullSize && scene.look == "night" {
      // Continue from the actual perimeter samples. A hole around the whole
      // playable mesh keeps the forest floor from covering dips in the pitch.
      var border = Array(0..<columns)
      border += (1..<rows).map { $0 * columns + columns - 1 }
      border += (0..<(columns - 1)).reversed().map { (rows - 1) * columns + $0 }
      border += (1..<(rows - 1)).reversed().map { $0 * columns }
      let start = UInt32(vertices.count)
      for index in border {
        let v = vertices[index]
        let angle = atan2(v.z / 4.2, v.x / 2.7)
        let edge = 1 + 0.035 * sin(5 * angle) + 0.022 * cos(9 * angle)
        vertices.append([10 * edge * cos(angle), -0.035, 13 * edge * sin(angle)])
      }
      for (i, index) in border.enumerated() {
        let next = (i + 1) % border.count
        let a = UInt32(index), b = UInt32(border[next])
        let c = start + UInt32(i), d = start + UInt32(next)
        indices.append(contentsOf: [a, c, d, d, b, a])
        strips.append(contentsOf: [2, 2])
      }
    }
    var descriptor = MeshDescriptor(name: SceneID.entry(scene.look).name)
    descriptor.positions = MeshBuffer(vertices)
    descriptor.primitives = .triangles(indices)
    descriptor.materials = .perFace(strips)
    let look = scene.look ?? "day"
    let palette = Daylit.looks.contains(look) ? Daylit.ground(look, scene.surface) : GroundColors(scene.surface)
    let colors: [Int]
    switch scene.look {
    case "night", "neon":
      let dark = scene.look == "night" ? Night.ground(scene.surface) : Neon.ground(scene.surface)
      colors = [dark.pitch, dark.pitch, dark.rough]
    case "bw": colors = [0xe6e6e6, 0xfafafa, 0x545454]
    default: colors = [palette.pitch, palette.stripe, palette.rough]
    }
    let turf = colors.map {
      let tint = UIColor(cgColor: color($0))
      if scene.look == "night" || scene.look == "tournament" {
        return SimpleMaterial(color: tint, roughness: 1, isMetallic: false)
      }
      return SimpleMaterial(color: tint, isMetallic: false)
    }
    earth.model = try ModelComponent(mesh: .generate(from: [descriptor]), materials: turf)
  }
}

extension PitchSession {
  /// The standing player in fixed world coordinates, for placing a life-size pitch once.
  public var spatialStance: SIMD3<Float> {
    let x = scene.thrower?.x ?? 0, y = scene.thrower?.y ?? 0
    return [Float(scene.neighboursTurned ? -x : x), 0, Float(scene.neighboursTurned ? y-4 : 4-y)]
  }

  /// Play the recorded action from a restored, bundled demonstration position.
  public func showRecordedThrow(_ action: String) throws {
    struct Applied: Decodable { let ok: Bool; let recording: Recording? }
    let result: Applied = try read("apply", action)
    guard result.ok, let recording = result.recording else { throw PitchError("Invalid recorded throw") }
    dismissHandoff()
    try beginPlayback(recording)
  }

  /// A tap in the tabletop's fixed Team A frame, before visual scaling.
  public func spatialTarget(_ point: SIMD3<Float>, stance: Bool) throws {
    let turned = scene.neighboursTurned
    let x = Double(turned ? -point.x : point.x)
    let y = Double(turned ? 4 + point.z : 4 - point.z)
    if need?.kind == "punish", acceptsInput, let bounds = need?.bounds {
      cursor = GroundMark(x: max(bounds.xMin, min(bounds.xMax, x)), y: max(bounds.yMin, min(bounds.yMax, y)))
      try settleScene()
      revision += 1
      return
    }
    guard canAim else { return }
    try replan(stance ? "setStance" : "setTarget", #"{"x":\#(x),"y":\#(y),"snap":true}"#)
  }
}
#endif
