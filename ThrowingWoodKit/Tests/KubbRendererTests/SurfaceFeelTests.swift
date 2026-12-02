import Foundation
import KubbEngine
import KubbPitch
import Testing

@testable import KubbRenderer

/// Every surface the engine's scenes use has a haptic, a sound and a look here, and a
/// surface this build does not know never fails a lookup. Build 350 crashed on the first
/// landing on Court and Mars: a new surface had no landing sharpness, force-unwrapped
/// (PitchFeedback.swift). A scene's sounds are its own (SceneSounds; docs/FEEL.md).
struct SurfaceFeelTests {
  /// The surface ids of the vendored engine's catalogue (`scenes()`), each scene's.
  private func engineSurfaces() throws -> [(scene: String, surface: String)] {
    let engine = try Engine(appVersion: "test")
    let list = try #require(try JSONNode.parse(engine.call("scenes"))["scenes"]?.items)
    return list.flatMap { e in
      (e["surfaces"]?.items.compactMap(\.string) ?? []).map { (e["id"]?.string ?? "", $0) }
    }
  }

  @Test func everyCatalogueSurfaceHasHapticsAudioAndALook() throws {
    let pairs = try engineSurfaces()
    #expect(pairs.count >= 9)
    for (scene, id) in pairs {
      let surface = try #require(Surface(rawValue: id), "\(scene): the app knows the engine's surface \(id)")
      // haptics: one landing pulse, of a strength and sharpness Core Haptics takes
      for strength in [0.0, 0.5, 1.0] {
        let pulses = PitchHaptic.landing(surface, strength).pulses
        #expect(pulses.count == 1, "\(id)")
        for p in pulses {
          #expect((0...1).contains(p.intensity) && p.intensity > 0, "\(id)")
          #expect((0...1).contains(p.sharpness), "\(id)")
        }
      }
      // audio: a landing on it sounds where its voice says, in its own scene's kit
      let cues = timeline(landing: id).feedback(projectileID: "baton", floor: surface)
      let landing = try #require(cues.first)
      #expect(landing.cue.haptic == .landing(surface, 0.5))
      if surface.landingVoice != nil {
        #expect(landing.cue.sound == .land(surface, gain: 0.25 + 0.6 * 0.5), "\(id)")
      } else {
        #expect(landing.cue.sound == nil, "\(id): the natural ground lands silent, as on the web")
      }
      _ = SceneSounds.kit(scene)
      // a look: its ground in its own scene and in the night and neon palettes, its map
      let ground = Daylit.ground(scene, surface)
      #expect(ground.pitch >= 0 && ground.line >= 0, "\(id)")
      _ = GroundColors(surface)
      _ = Night.ground(surface)
      _ = Neon.ground(surface)
      _ = MapPaint.of(scene, surface)
      #expect(SceneID.entry(scene).surfaces.contains(surface), "\(scene)")
    }
  }

  /// The Court plays on foam (engine 1.10.0), and Black & White on grass alone.
  @Test func courtIsFoamAndBlackAndWhiteIsGrass() throws {
    #expect(SceneID.entry("court").surfaces == [.foam])
    #expect(Surface.foam.name == "Foam")
    #expect(SceneID.entry("bw").surfaces == [.grass])
    #expect(SceneID.catalogue.allSatisfy { $0.surfaces.count == 1 && $0.sets.count == 1 })
    #expect(Surface(rawValue: "acrylic") == nil)
    #expect(Surface.foam.landingVoice == .foamThud && Surface.grid.landingVoice == .gridTone)
    // the foam's haptic is soft and dull: lighter than any other surface's, and duller
    // than every firm one (only powder snow is duller)
    let foam = PitchHaptic.landing(.foam, 1).pulses[0]
    for s in Surface.allCases where s != .foam {
      let other = PitchHaptic.landing(s, 1).pulses[0]
      #expect(foam.intensity < other.intensity, "\(s)")
      if s != .snow { #expect(foam.sharpness < other.sharpness, "\(s)") }
    }
  }

  /// A surface this build does not know (a newer engine's) reads as grass wherever it is
  /// decoded, so no view, recording or landing fails for it.
  @Test func anUnknownSurfaceReadsAsGrass() throws {
    #expect(try JSONDecoder().decode(Surface.self, from: Data(#""lava""#.utf8)) == .grass)
    #expect(try JSONDecoder().decode(Surface.self, from: Data(#""foam""#.utf8)) == .foam)
    let cues = timeline(landing: "lava").feedback(projectileID: "baton")
    #expect(cues.first?.cue.haptic == .landing(.grass, 0.5))
  }

  /// Techno rings at its impacts, and each sounds on the grid as well as tapping.
  @Test func technoRingsSoundOnTheFloor() throws {
    let t = try JSONDecoder().decode(
      Recording.Timeline.self,
      from: Data(
        #"{"bursts":[],"batonLanding":{"t":0.4,"strength":0.5,"surface":"grid"},"impacts":[{"t":0.9,"x":0,"y":6,"id":"k1","with":"kubb","strength":0.5}]}"#
          .utf8))
    let cues = t.feedback(projectileID: "baton", rings: true, floor: .grid)
    #expect(cues.count == 2)
    #expect(cues[1].cue.sound == .land(.grid, gain: 0.25 + 0.6 * 0.3))
    #expect(cues[1].cue.haptic == .impact(0.5))
  }

  /// Techno's sounds are made in code: short, pitched, under full scale, faded out, the
  /// same every launch; calm (Reduce Motion) holds the pitch.
  @Test func technoSoundsAreMadeInCode() {
    #expect(SceneSounds.kit("neon") == .techno)
    #expect(SceneSounds.kit("court") == .hall)
    for scene in ["day", "beach", "night", "tournament", "snow", "bw", "mars", nil] {
      #expect(SceneSounds.kit(scene) == .wood)
    }
    let made: [(String, [Float], Double)] =
      SceneSounds.hitSteps.map { ("hit \($0)", SceneSounds.technoHit(step: $0), 0.18) }
      + SceneSounds.floorSteps.map { ("floor \($0)", SceneSounds.technoFloor(step: $0), 0.24) }
      + [("king", SceneSounds.technoKing(), 0.95), ("foam", SceneSounds.foamThud(), 0.12)]
      + [("calm hit", SceneSounds.technoHit(step: 0, calm: true), 0.18), ("calm king", SceneSounds.technoKing(calm: true), 0.95)]
    for (name, samples, seconds) in made {
      #expect(samples.count == Int((seconds * SceneSounds.rate).rounded()), "\(name)")
      let peak = samples.map(abs).max() ?? 0
      #expect(peak > 0.45 && peak <= 0.5001, "\(name)")
      let finite = samples.allSatisfy { $0.isFinite }
      #expect(finite, "\(name)")
      #expect(samples.last == 0, "\(name): faded out")
    }
    #expect(SceneSounds.technoHit(step: 0) == SceneSounds.technoHit(step: 0))
    #expect(SceneSounds.technoHit(step: 0) != SceneSounds.technoHit(step: 7))
    #expect(SceneSounds.technoHit(step: 0) != SceneSounds.technoHit(step: 0, calm: true))
    #expect(SceneSounds.technoKing() != SceneSounds.technoKing(calm: true))
  }

  private func timeline(landing surface: String) -> Recording.Timeline {
    try! JSONDecoder().decode(
      Recording.Timeline.self,
      from: Data(#"{"bursts":[],"batonLanding":{"t":0.4,"strength":0.5,"surface":"\#(surface)"}}"#.utf8))
  }
}
