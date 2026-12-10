import Foundation

/// Scene first (Throwing Wood 2.1.2, the canvas's Scenes board; Jamie, 2026-12-09; the
/// web's src/ui/scene-tiles.js `SCENE_INFO`, `SCENE_GROUPS`, `SCENE_TEXT`): the picker's
/// three labelled rows, Everyday, Demanding and Unreal (the engine's own `group`), each
/// scene's feeling in a few words and in one line, and the words around the picker and
/// the plate. The web's words, so tested.
public enum SceneWords {
  public struct Info: Equatable, Sendable {
    /// A few words: "changes as you play".
    public let short: String
    /// One line: "A pitch that is different at the end of the match from the start."
    public let feel: String
  }

  /// The rows, from easy to hard: the engine's group and the row's word.
  public static let groups: [(id: String, word: String)] = [
    ("everyday", "Everyday"),
    ("demanding", "Demanding"),
    ("unreal", "Unreal"),
  ]

  /// Each scene's feeling (the Scenes board's words).
  public static let info: [String: Info] = [
    "day": Info(short: "forgiving", feel: "Forgiving and relaxed: a weekend pitch in the corner of the park."),
    "beach": Info(
      short: "casual",
      feel: "Casual. Kubbs are easy to place, and a kubb that has settled into the sand is hard to topple."),
    "night": Info(short: "magical", feel: "Magical, and the trickiest of the everyday three."),
    "tournament": Info(short: "fair", feel: "Fair. The pitch gives the least help and the least trouble."),
    "court": Info(short: "hard but readable", feel: "The hardest real ground in the game, and the easiest to read."),
    "snow": Info(short: "changes as you play", feel: "A pitch that is different at the end of the match from the start."),
    "bw": Info(short: "the gentlest", feel: "Simple, even, friendly. The gentlest scene."),
    "neon": Info(short: "wild", feel: "Wild and unfamiliar: nothing learned on grass carries over."),
    "mars": Info(short: "the hardest", feel: "The strangest place to throw, and the last one to master."),
  ]

  public static let pick = "Pick a scene"
  public static let change = "CHANGE"
  public static let cancel = "CANCEL"
  public static let done = "DONE"
  /// The picker's go button from PLAY A BOT: "PLAY SNOW".
  public static func play(_ name: String) -> String { "PLAY \(name.uppercased())" }
  /// The plate's CHANGE for VoiceOver: "Change the scene, Snow".
  public static func changeScene(_ name: String) -> String { "Change the scene, \(name)" }

  /// The row's word for a scene ("Demanding"), nil for a scene not listed.
  public static func groupWord(_ id: String) -> String? {
    guard info[id] != nil else { return nil }
    let g = SceneID.catalogue.first { $0.id == id }?.group
    return groups.first { $0.id == g }?.word
  }
  /// The plate's second line: "Demanding · changes as you play", nil for a scene not listed.
  public static func plateLine(_ id: String) -> String? {
    guard let g = groupWord(id), let i = info[id] else { return nil }
    return "\(g) · \(i.short)"
  }
  /// "Snow · Demanding · changes as you play", or the name alone.
  public static func short(_ id: String, _ name: String) -> String {
    plateLine(id).map { "\(name) · \($0)" } ?? name
  }
  /// The picker's line: "Snow, Demanding. A pitch that is different at the end of the
  /// match from the start.", or the name alone.
  public static func line(_ id: String, _ name: String) -> String {
    guard let g = groupWord(id), let i = info[id] else { return name }
    return "\(name), \(g). \(i.feel)"
  }
}
