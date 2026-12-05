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
