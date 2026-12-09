import Foundation
import KubbEngine

/// A pitch's own name and the house pitches' (Throwing Wood 2.1, the plan's "Pitch
/// names" and "House pitches"; the engine's docs/PITCH.md "Pitch names", the web's
/// src/net/pitch-names.js part 2).
///
/// - A pitch's name is spun by its maker from its scene's words (`pitch.name`), kept in
///   the pitch's document as the top-level key `pitchName` (every engine's `lobbyOf`
///   keeps an unknown top-level key, so a 1.13 member's writes carry it and the App
///   Store's 2.0 never shows it), and shown only when the engine's `pitch.checkName` takes
///   it: a document is anyone's to write, so a typed name there is never shown.
/// - A house pitch (the document's `house: { level }`) shows its fixed name
///   (`pitch.houseNames`) and is never renamed.
///
/// Every call is the newest engine's (2.1.0 and later); an engine without them gives nil.
public enum PitchNaming {
  public static let key = "pitchName"
  /// The lobby's words (the web's lobby.js).
  public static let spinAgain = "SPIN AGAIN"
  public static let spinFirst = "SPIN A NAME"
  public static let spinLabel = "Spin the pitch's name again"
  public static func said(_ name: String) -> String { "This pitch is \(name)." }

  @MainActor static func call(_ engine: Engine, _ name: String, _ args: [(String, JS)]) -> JSONNode? {
    guard let text = try? engine.call("pitch." + name, json: JS.object(args).ascii),
      let value = (try? JSONNode.parse(text))?["value"], !value.isNull
    else { return nil }
    return value
  }

  /// The house pitches' names, `[level: name]`: empty from an engine without them.
  @MainActor public static func houseNames(_ engine: Engine) -> [String: String] {
    guard let v = call(engine, "houseNames", []) else { return [:] }
    var out: [String: String] = [:]
    for level in PlayingNow.houseLevels {
      if let n = v[level]?.string, !n.isEmpty { out[level] = n }
    }
    return out
  }

  /// A house pitch's level, from its document's mark (`house: { level }`), else nil.
  public static func houseLevel(_ doc: JSONNode?) -> String? {
    guard let level = doc?["house"]?["level"]?.string, PlayingNow.houseLevels.contains(level) else { return nil }
    return level
  }

  /// Whether the engine takes `name` as a pitch's name (typed text never passes).
  @MainActor public static func passes(_ engine: Engine, _ name: String?) -> Bool {
    guard let name, !name.isEmpty else { return false }
    return call(engine, "checkName", [("name", .string(name))])?["ok"]?.bool == true
  }

  /// The name to show for a pitch's document: a house pitch's fixed name, else the
  /// document's `pitchName` when the engine takes it, else nil.
  @MainActor public static func shown(_ engine: Engine, doc: JSONNode?) -> String? {
    if let level = houseLevel(doc), let fixed = houseNames(engine)[level] { return fixed }
    let name = doc?[key]?.string
    return passes(engine, name) ? name : nil
  }

  /// A name spun from the scene's words: both words open, so a spin again changes both
  /// where it can. Nil from an engine without pitch names.
  @MainActor public static func spin(_ engine: Engine, scene: String, seed: Int, current: (first: String, second: String)? = nil)
    -> (name: String, first: String, second: String)?
  {
    var args: [(String, JS)] = [("scene", .string(scene)), ("seed", .int(seed))]
    if let current {
      args.append(("parts", .object([("first", .string(current.first)), ("second", .string(current.second))])))
      args.append(("lock", .array([])))
    }
    guard let v = call(engine, "name", args), let name = v["name"]?.string,
      let first = v["parts"]?["first"]?.string, let second = v["parts"]?["second"]?.string
    else { return nil }
    return (name, first, second)
  }

  /// A name spun until it differs from `before` (at most four tries), as the web's
  /// SPIN AGAIN does.
  @MainActor public static func spinNew(_ engine: Engine, scene: String, before: String?, seed: () -> Int) -> String? {
    var spun: (name: String, first: String, second: String)?
    for _ in 0..<4 {
      spun = spin(engine, scene: scene, seed: seed(), current: spun.map { ($0.first, $0.second) })
      if let s = spun, s.name != before { break }
    }
    return spun?.name
  }

  /// `doc` (already `lobbyOf`'s) with the pitch's name: nil when the name does not pass,
  /// the pitch is a house pitch, a match runs, or nothing changes.
  @MainActor public static func with(_ engine: Engine, lobby doc: JSONNode, name: String) -> JSONText? {
    guard doc.kind == .object, passes(engine, name), houseLevel(doc) == nil,
      doc["started"]?.bool != true, doc[key]?.string != name
    else { return nil }
    let fields: [(String, JS)] = doc.members.filter { $0.key != key }.map { ($0.key, .raw($0.value.raw)) }
    return JS.object(fields + [(key, .string(name))]).json
  }
}
