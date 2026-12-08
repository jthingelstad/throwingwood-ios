import Foundation

/// The scenes' colours, read from the engine (`wood.palette`, engine 1.13.7): the web's
/// values for every scene (Jamie, 2026-12-04: "engine keeps the web's colours for every
/// scene"), so the iPhone, the TV and the Vision Pro paint a scene's ground as the web does
/// and keep no copy of their own. Read once, from the private engine that serves
/// `wood.sets` (`WoodEngine`).
enum ScenePalette {
  /// The colours of each scene's `ground` entry by id (day, beach, night, tournament,
  /// court, snow, bw, neon, mars); empty when the engine cannot answer, and callers keep
  /// their own colours.
  static let grounds: [String: [String: Int]] = {
    guard let json = try? WoodEngine.shared.call("wood.palette", [:]),
      let root = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any],
      let scenes = root["scenes"] as? [String: Any]
    else { return [:] }
    let colours = ["pitch", "stripe", "rough", "speck", "sky", "haze", "line"]
    return scenes.compactMapValues { scene in
      guard let g = (scene as? [String: Any])?["ground"] as? [String: Any] else { return nil }
      return Dictionary(uniqueKeysWithValues: colours.compactMap { k in (g[k] as? NSNumber).map { (k, $0.intValue) } })
    }
  }()

  /// Every number of each scene's `ground` entry by id, colours and alphas alike (Camping's
  /// glow, edge and rim; Techno's grid, floor, sheen and alphas): what `served` reads.
  static let values: [String: [String: Double]] = {
    guard let json = try? WoodEngine.shared.call("wood.palette", [:]),
      let root = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any],
      let scenes = root["scenes"] as? [String: Any]
    else { return [:] }
    return scenes.compactMapValues { scene in
      guard let g = (scene as? [String: Any])?["ground"] as? [String: Any] else { return nil }
      return g.compactMapValues { v in
        guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
        return n.doubleValue
      }
    }
  }()

  /// A dark scene's ground on the surface the engine's entry describes (Camping's grass,
  /// Techno's grid floor) as the engine has it, so a served look recolours it (Codex on
  /// #193): each colour and alpha the entry has replaces `base`'s; the grid's spacing and
  /// what the engine lacks keep `base`'s. `base` alone when the engine has no such scene.
  static func served(_ id: String, over base: SceneGround) -> SceneGround {
    guard let g = values[id] else { return base }
    func rgb(_ k: String, _ or: Int) -> Int { g[k].map { Int($0) } ?? or }
    func alpha(_ k: String, _ or: Double) -> Double { g[k] ?? or }
    var s = base
    s.pitch = rgb("pitch", s.pitch)
    s.rough = rgb("rough", s.rough)
    s.speck = rgb("speck", s.speck)
    s.sky = rgb("sky", s.sky)
    s.line = rgb("line", s.line)
    s.glow = rgb("glow", s.glow)
    s.edge = rgb("edge", s.edge)
    s.rim = rgb("rim", s.rim)
    s.grid = rgb("grid", s.grid)
    s.sheen = rgb("sheen", s.sheen)
    if let floor = s.floor { s.floor = rgb("floor", floor) }
    s.pitchAlpha = alpha("pitchAlpha", s.pitchAlpha)
    s.gridAlpha = alpha("gridAlpha", s.gridAlpha)
    s.reflect = alpha("reflect", s.reflect)
    return s
  }

  /// A scene's piece tones as the engine has them (`wood`, `stake`, `ink`, `kingMark`,
  /// `batonShade`; core/palette): what `PiecePaint.of` lays over the app's own.
  struct PieceEntry: Equatable {
    var wood: [String: Int] = [:], stake: [String: Int] = [:]
    var ink, kingMark, batonShade: Int?
  }

  /// Each scene's piece tones by id, from the app's wood engine; empty when it cannot answer.
  static let pieces: [String: PieceEntry] = pieces(from: .shared)

  /// Each scene's piece tones by id, as `wood` answers them.
  static func pieces(from wood: WoodEngine) -> [String: PieceEntry] {
    guard let json = try? wood.call("wood.palette", [:]),
      let root = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any],
      let scenes = root["scenes"] as? [String: Any]
    else { return [:] }
    func rgb(_ v: Any?) -> Int? {
      guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
      return n.intValue
    }
    func tones(_ v: Any?) -> [String: Int] { ((v as? [String: Any]) ?? [:]).compactMapValues(rgb) }
    return scenes.compactMapValues { scene in
      guard let s = scene as? [String: Any] else { return nil }
      return PieceEntry(
        wood: tones(s["wood"]), stake: tones(s["stake"]), ink: rgb(s["ink"]), kingMark: rgb(s["kingMark"]),
        batonShade: rgb(s["batonShade"]))
    }
  }

  /// The palette's id for a scene's look; the app's Snow is "minnesota" in its catalogue.
  static func id(_ look: String) -> String { look == "minnesota" ? "snow" : look }

  /// A daylight ground from the engine: pitch, rough, speck, sky, haze and line from the
  /// scene's entry, the stripe from the entry when it has one (the Tournament) and
  /// otherwise `stripe`. A key the entry lacks (Court's speck: it draws none) keeps
  /// `fallback`'s. Nil when the engine has no such scene.
  static func ground(_ look: String, fallback: GroundColors) -> GroundColors? {
    guard let g = grounds[id(look)] else { return nil }
    func rgb(_ key: String, _ or: Int) -> Int { g[key] ?? or }
    return GroundColors(
      pitch: rgb("pitch", fallback.pitch), stripe: rgb("stripe", fallback.stripe),
      rough: rgb("rough", fallback.rough), speck: rgb("speck", fallback.speck),
      sky: rgb("sky", fallback.sky), haze: rgb("haze", fallback.haze), line: rgb("line", fallback.line))
  }
}
