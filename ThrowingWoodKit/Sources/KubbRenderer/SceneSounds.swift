import Foundation

/// A scene's sounds (the owner, 2026-12-01: "Unique sounds, like sets, is part of the
/// plan"): a scene, its surface, its set and its sounds are one unit. Most scenes play the
/// recorded wood (`Sounds/knock-*.wav`) and the web's king chord; the Court plays its knocks
/// in the hall's early reflection and lands on a foam mat; Techno (`neon`) plays sounds of
/// its own, made here in code ("imagine what a Kubb set in TRON would be like"): short,
/// electronic and pitched, never a recording. docs/FEEL.md "A scene's sounds".
///
/// Everything here is a pure function of its arguments: mono samples at `rate`, peaks
/// under 1, the same every launch. PitchAudio puts them in buffers once.
public enum SceneSounds {
  /// Which family of sounds a scene plays.
  public enum Kit: Equatable, Sendable {
    /// The recorded wood and the web's chord.
    case wood
    /// The wood with the hall's early reflection (PitchAudio.courtKnock).
    case hall
    /// Techno's synthesized hits, floor tones and fall.
    case techno
  }

  public static func kit(_ scene: String?) -> Kit {
    switch scene {
    case "neon": .techno
    case "court": .hall
    default: .wood
    }
  }

  public static let rate = 48_000.0

  /// Techno's pitches for a hit, in semitones over A5 (880 Hz): a minor pentatonic, so any
  /// run of hits sounds like a phrase rather than noise.
  public static let hitSteps: [Double] = [0, 3, 5, 7, 10]
  /// ... and for the floor, round A2.
  public static let floorSteps: [Double] = [0, -2, 3]

  /// A baton or a kubb striking wood in Techno: a bright, soft-square blip that drops into
  /// its pitch, doubled a hair sharp for the shimmer, over a sub an octave down, with a
  /// click of noise at the front. `calm` (Reduce Motion): the pitch held, no drop.
  public static func technoHit(step: Double, calm: Bool = false) -> [Float] {
    let f0 = 880 * pow(2, step / 12)
    return render(0.18) { t, phase in
      let glide = calm ? 1 : 1 + 0.5 * exp(-t / 0.012)
      let f = f0 * glide
      let a = softSquare(phase(0, f))
      let b = softSquare(phase(1, f * 1.007))
      let sub = sin(2 * .pi * phase(2, f / 2))
      let envelope = attack(t, 0.0015) * exp(-t / 0.045)
      let click = t < 0.003 ? 0.25 * noise(t) * (1 - t / 0.003) : 0
      return envelope * (0.5 * a + 0.35 * b + 0.3 * sub) + click
    }
  }

  /// Wood meeting Techno's grid floor: a low triangle that falls into the floor ("dmmp")
  /// with a thin digital tick on top. `calm`: the pitch held.
  public static func technoFloor(step: Double, calm: Bool = false) -> [Float] {
    let base = 110 * pow(2, step / 12)
    return render(0.24) { t, phase in
      let f = calm ? base : base * (0.75 + 1.25 * exp(-t / 0.05))
      let body = triangle(phase(0, f)) + 0.25 * sin(2 * .pi * phase(1, 2 * f))
      let tick = 0.2 * sin(2 * .pi * phase(2, 2640)) * exp(-t / 0.008)
      return attack(t, 0.002) * exp(-t / 0.07) * body + tick
    }
  }

  /// The king falling in Techno: a de-rez, five soft-square notes stepping down an E minor
  /// chord, each bending into its pitch, the last held low with a slow warble. `calm`: no
  /// bend and no warble.
  public static func technoKing(calm: Bool = false) -> [Float] {
    let notes: [(f: Double, start: Double, decay: Double)] = [
      (1318.5, 0, 0.08), (987.77, 0.09, 0.08), (783.99, 0.18, 0.08), (659.26, 0.27, 0.08), (329.63, 0.36, 0.3),
    ]
    return render(0.95) { t, phase in
      var sum = 0.0
      for (i, n) in notes.enumerated() where t >= n.start {
        let dt = t - n.start
        let bend = calm ? 1 : 1 + 0.06 * exp(-dt / 0.02)
        let warble = calm || i < notes.count - 1 ? 1 : 1 + 0.015 * sin(2 * .pi * 7 * dt)
        sum += attack(dt, 0.003) * exp(-dt / n.decay) * softSquare(phase(i, n.f * bend * warble))
      }
      return 0.3 * sum
    }
  }

  /// Wood landing on the Court's foam mat: a soft, low, dull thud, a falling sine with a
  /// little dark noise and no ring (duller than the hall's knock).
  public static func foamThud() -> [Float] {
    var dark = 0.0
    return render(0.12) { t, phase in
      let f = 70 + 50 * exp(-t / 0.02)
      dark += 0.05 * (noise(t) - dark)
      let body = sin(2 * .pi * phase(0, f)) * attack(t, 0.001) * exp(-t / 0.028)
      return body + 1.6 * dark * exp(-t / 0.012)
    }
  }

  // MARK: - Making them

  /// `duration` seconds of `sample(t, phase)`, where `phase(i, f)` is oscillator i's phase
  /// in cycles advanced at frequency f (so a gliding pitch stays continuous; ask each
  /// oscillator at most once a sample), normalized
  /// to a peak of `peak`, with a 4 ms fade at the end so nothing clicks.
  static func render(
    _ duration: Double, peak: Double = 0.5, _ sample: (Double, (Int, Double) -> Double) -> Double
  ) -> [Float] {
    let count = Int((duration * rate).rounded())
    var phases = [Double](repeating: 0, count: 8)
    var out = [Double](repeating: 0, count: count)
    for n in 0..<count {
      let t = Double(n) / rate
      // each oscillator is asked once a sample, so each call advances it one sample
      out[n] = sample(t) { i, f in
        phases[i] = (phases[i] + f / rate).truncatingRemainder(dividingBy: 1)
        return phases[i]
      }
      let tail = Double(count - 1 - n) / (0.004 * rate)
      if tail < 1 { out[n] *= tail }
    }
    let top = out.map(abs).max() ?? 0
    let scale = top > 0 ? peak / top : 0
    return out.map { Float($0 * scale) }
  }

  private static func attack(_ t: Double, _ length: Double) -> Double { min(1, t / length) }

  /// A square's first three odd harmonics: square in character, without its aliasing.
  private static func softSquare(_ phase: Double) -> Double {
    let w = 2 * .pi * phase
    return sin(w) + sin(3 * w) / 3 + sin(5 * w) / 5
  }

  private static func triangle(_ phase: Double) -> Double { 1 - 4 * abs((phase + 0.25).truncatingRemainder(dividingBy: 1) - 0.5) }

  /// Repeatable noise in -1...1 from the time alone.
  private static func noise(_ t: Double) -> Double {
    var x = UInt64(t * rate) &* 0x9E37_79B9_7F4A_7C15
    x ^= x >> 29
    x = x &* 0xBF58_476D_1CE4_E5B9
    x ^= x >> 32
    return Double(x % 2_000_001) / 1_000_000 - 1
  }
}
