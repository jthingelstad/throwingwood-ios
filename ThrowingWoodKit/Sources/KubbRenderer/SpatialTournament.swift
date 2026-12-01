#if os(visionOS)
import RealityKit
import UIKit

/// All locations are in the player's fixed Team A frame. Turning one's head
/// changes the apparent direction of a sound without moving its pitch.
@MainActor final class SpatialTournament {
  let root = Entity()
  let neighbours = TournamentNeighbours()
  private var courts: [Int: Court] = [:]
  private var voices: [(controller: AudioPlaybackController, gain: Double)] = []
  private var showingLive = false
  private let turf = ModelEntity()
  private var timber: [String: ModelEntity] = [:]

  init() {
    root.name = "Tournament field"
    root.addChild(Self.sign(1))
    let palette = Daylit.ground("tournament", .grass)
    // A continuous tournament lawn surrounds the actual sampled player terrain.
    let surround = SimpleMaterial(color: UIColor(cgColor: color(palette.rough)), roughness: 1, isMetallic: false)
    for (width, depth, x, z): (Float, Float, Float, Float) in [
      (18.3, 48, -11.85, 0), (18.3, 48, 11.85, 0),
      (5.4, 19.8, 0, -14.1), (5.4, 19.8, 0, 14.1)
    ] {
      let lawn = ModelEntity(mesh: .generatePlane(width: width, depth: depth), materials: [surround])
      lawn.position = [x, -0.025, z]
      root.addChild(lawn)
    }
    for (x, z, tint): (Float, Float, Int) in [(4.2, -19.5, 0xd8343c), (-12, -20.5, 0x2a5fb0)] {
      let tent = Self.canopy(tint: tint)
      tent.position = [x, 0, z]
      root.addChild(tent)
    }
    for i in 0..<8 {
      let rgb = i.isMultiple(of: 2) ? palette.pitch : palette.stripe
      let grass = SimpleMaterial(color: UIColor(cgColor: color(rgb)), roughness: 1, isMetallic: false)
      let stripe = ModelEntity(mesh: .generateBox(size: [5, 0.02, 1]), materials: [grass])
      stripe.position = [0, -0.012, Float(i) - 3.5]
      turf.addChild(stripe)
    }
  }

  private static func canopy(tint: Int) -> Entity {
    let tent = Entity()
    let canvas = SimpleMaterial(color: .white, roughness: 1, isMetallic: false)
    let valance = SimpleMaterial(color: UIColor(cgColor: color(tint)), roughness: 1, isMetallic: false)
    let top = ModelEntity(mesh: .generateBox(size: [3, 0.18, 3]), materials: [valance])
    top.position.y = 2.1
    tent.addChild(top)
    for side: Float in [-1, 1] {
      let roof = ModelEntity(mesh: .generatePlane(width: 3, depth: 1.62), materials: [canvas])
      roof.position = [0, 2.46, side * 0.75]
      roof.orientation = simd_quatf(angle: side * 0.37, axis: [1,0,0])
      tent.addChild(roof)
      for end: Float in [-1, 1] {
        let leg = ModelEntity(mesh: .generateCylinder(height: 2.1, radius: 0.032), materials: [canvas])
        leg.position = [end * 1.44, 1.05, side * 1.44]
        tent.addChild(leg)
      }
    }
    return tent
  }

  private static func sign(_ number: Int) -> Entity {
    let sign = Entity()
    sign.name = "Pitch sign \(number)"
    let corner = Tournament.marker(turned: false)
    sign.position = [Float(corner.x), 0, Float(4 - corner.y)]
    let dark = SimpleMaterial(color: UIColor(cgColor: color(0x153e36)), roughness: 1, isMetallic: false)
    let panel = ModelEntity(mesh: .generateBox(size: [0.48, 0.37, 0.028], cornerRadius: 0.018), materials: [dark])
    panel.position.y = 0.55
    sign.addChild(panel)
    let post = ModelEntity(mesh: .generateBox(size: [0.035, 0.45, 0.035]), materials: [dark])
    post.position.y = 0.225
    sign.addChild(post)
    let mesh = MeshResource.generateText(String(number), extrusionDepth: 0.002, font: .boldSystemFont(ofSize: 0.29))
    let numeral = ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: .white)])
    let center = numeral.visualBounds(relativeTo: numeral).center
    for side: Float in [1, -1] {
      let face = numeral.clone(recursive: false)
      face.orientation = simd_quatf(angle: side == 1 ? 0 : .pi, axis: [0,1,0])
      face.position = [-side * center.x, -center.y, side * 0.017]
      panel.addChild(face)
    }
    return sign
  }

  @MainActor private final class Court {
    let root = Entity()
    let source = Entity()
    var pieces: [String: ModelEntity] = [:]

    init(_ pitch: NeighbourPitch, turf: ModelEntity) {
      root.name = "Pitch \(pitch.number)"
      root.position = [Float(pitch.dx), 0, -Float(pitch.dy)]
      root.addChild(turf.clone(recursive: true))
      root.addChild(SpatialTournament.sign(pitch.number))
      source.name = "Pitch \(pitch.number) sounds"
      source.position.y = 0.15
      // The shared gain model already accounts for the distance between pitches.
      source.components.set(SpatialAudioComponent(distanceAttenuation: .rolloff(factor: 0)))
      root.addChild(source)
    }
  }

  func tick(session: PitchSession, dt: Double, emit: (Entity, NeighbourSound) -> Void) {
    let want = TournamentNeighbours.want(look: session.scene.look, inMatch: true,
                                          reduced: session.reduceMotion, seed: session.neighbourSeed)
    if want != neighbours.open { stopSounds() }
    neighbours.want(want)
    let moved = neighbours.tick(dt)
    if neighbours.live && (moved || !showingLive), let field = neighbours.drawn(turned: false) {
      draw(field.pitches)
    } else if !neighbours.live && (showingLive || courts.isEmpty) {
      draw(Tournament.neighbours)
    }
    showingLive = neighbours.live
    let due = neighbours.takeCues()
    guard !session.ownKnockNear(NeighbourSounds.ownGap / 2) else { return }
    for (pitch, cue) in due {
      guard let court = courts[pitch.id + 1] else { continue }
      let gain = NeighbourSounds.gain(distance: hypot(pitch.offset.x, pitch.offset.y), kind: cue.kind, level: cue.level)
      guard gain > 0 else { continue }
      emit(court.source, NeighbourSound(kind: cue.kind, gain: gain, pan: 0))
    }
  }

  func play(on source: Entity, sound: NeighbourSound, take: AudioFileResource) {
    voices.removeAll { !$0.controller.isPlaying }
    if voices.count >= NeighbourSounds.voices {
      guard let i = NeighbourSounds.voice(gains: voices.map(\.gain), gain: sound.gain) else { return }
      voices.remove(at: i).controller.stop()
    }
    let voice = source.prepareAudio(take)
    voice.gain = 20 * log10(sound.gain)
    voice.speed = sound.rate
    voice.play()
    voices.append((voice, sound.gain))
  }

  private func draw(_ pitches: [NeighbourPitch]) {
    let present = Set(pitches.map(\.number))
    for number in courts.keys where !present.contains(number) {
      courts.removeValue(forKey: number)?.root.removeFromParent()
    }
    for pitch in pitches {
      let court: Court
      if let existing = courts[pitch.number], existing.root.position == SIMD3(Float(pitch.dx), 0, -Float(pitch.dy)) {
        court = existing
      } else {
        courts[pitch.number]?.root.removeFromParent()
        court = Court(pitch, turf: turf)
        courts[pitch.number] = court
        root.addChild(court.root)
      }
      var present = Set<String>()
      for piece in pitch.pieces {
        let id = piece.kind == "stake" ? "stake \(piece.x) \(piece.y)" : piece.id
        present.insert(id)
        let model: ModelEntity
        if let existing = court.pieces[id] { model = existing }
        else {
          let template = timber[piece.kind] ?? SpatialPitch.makeWood(piece, set: "usa", look: "tournament")
          timber[piece.kind] = template
          model = template.clone(recursive: true)
          model.name = id
          court.pieces[id] = model
          court.root.addChild(model)
        }
        model.position = [Float(piece.x), Float(piece.z), Float(4 - piece.y)]
        model.orientation = simd_quatf(ix: Float(piece.qx), iy: Float(piece.qz), iz: Float(-piece.qy), r: Float(piece.qw))
      }
      for id in court.pieces.keys where !present.contains(id) {
        court.pieces.removeValue(forKey: id)?.removeFromParent()
      }
    }
  }

  func stopSounds() {
    for voice in voices { voice.controller.stop() }
    voices.removeAll()
  }

  func close() {
    neighbours.close()
    stopSounds()
    root.removeFromParent()
  }
}
#endif
