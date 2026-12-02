import Foundation

/// The pieces' sizes and masses as the engine makes them, read from its own Lua
/// (core/body.lua's `tw.body.kinds`, `tw.body.massOf` and `tw.body.tune`, with the host's
/// pointer tune in force, which puts in the faithful pieces: tune/faithful.lua), so an
/// inspector shows the engine's numbers and never types them.
///
/// Read once from a short-lived engine of its own (its own Lua state, closed when read),
/// never the player's session.
public struct PieceSpecs: Sendable, Equatable {
  public struct Kind: Sendable, Equatable {
    public enum Shape: String, Sendable { case box, capsule }
    public let shape: Shape
    /// A box's half extents (m): hx and hy across, hz along its long axis (up when it
    /// stands). 0 for a capsule.
    public let hx, hy, hz: Double
    /// A capsule's segment half length and radius (m), and its whole length end to end.
    /// 0 for a box.
    public let halfLength, radius, length: Double
    /// kg, as the engine gives a new body of this kind (`body.massOf`).
    public let mass: Double
    /// Never moves (a stake): its mass is never used.
    public let isStatic: Bool
    /// The chamfer cut off each long edge (m each way), 0 where the piece is square.
    public let bevel: Double
    /// The rounded rim of a flat end (m), 0 for a capsule's dome.
    public let rim: Double

    /// The whole piece across, across and along (m): a box's 2hx, 2hy, 2hz; a capsule's
    /// diameter, diameter and length.
    public var size: (x: Double, y: Double, z: Double) {
      shape == .box ? (2 * hx, 2 * hy, 2 * hz) : (2 * radius, 2 * radius, length)
    }
  }

  /// The engine the numbers came from (`engineVersion`) and the tune in force.
  public let engineVersion: String
  public let tune: String
  public let kubb, king, baton, stake: Kind
  /// The faithful pieces' switches as the tune left them (core/body.lua `body.tune`).
  public let realWeights: Bool
  public let batonEnd: Bool
  public let batonRim: Double
  public let bevel: Bool
  public let bevelSize: Double
  public let rimPoints: Int
  /// The stakes as they stand on the pitch (world.addStakes): their height above the
  /// ground (`world.tune.stakeHeight`) and radius (`pitch.stakeRadius`), in m. The `stake`
  /// kind's own numbers are the body's template, which the pitch's stakes resize.
  public let stakeHeight: Double
  public let stakeRadius: Double
  /// How each surface treats wood (core/world.lua `world.surfaces`): every number its
  /// parameter set has, by the engine's own names (`mu` friction, `e` restitution, `roll`
  /// rolling resistance, and whatever else that engine gives), keyed by surface id.
  public let surfaces: [String: [String: Double]]

  /// The engine's numbers, read once and kept.
  public static func load() throws -> PieceSpecs { try loaded.get() }

  private static let loaded: Result<PieceSpecs, any Error> = Result { try read() }

  /// A fresh engine (its own Lua state: `engineVersion`, `useTune` pointer, as every host
  /// starts one) and a practice, so the tune's pieces are the ones in force, then one
  /// chunk that reads them. The state closes when the engine goes.
  static func read() throws -> PieceSpecs {
    let engine = try Engine(appVersion: "piece-specs")
    _ = try engine.call("new", json: #"{"mode":"practice"}"#)
    try engine.run(chunk, name: "=pieceSpecs")
    let text = try engine.callGlobal("__kubbPieceSpecs")
    let wire = try JSONDecoder().decode(Wire.self, from: Data(text.utf8))
    func kind(_ name: String) throws -> Kind {
      guard let k = wire.kinds[name] else { throw EngineError.lua("pieceSpecs: no kind \(name)") }
      guard let shape = Kind.Shape(rawValue: k.shape) else { throw EngineError.lua("pieceSpecs: shape \(k.shape)") }
      return Kind(
        shape: shape, hx: k.hx, hy: k.hy, hz: k.hz, halfLength: k.hl, radius: k.r, length: k.length,
        mass: k.mass, isStatic: k.isStatic, bevel: k.bevel, rim: k.rim)
    }
    return PieceSpecs(
      engineVersion: engine.engineVersion, tune: Engine.tune,
      kubb: try kind("kubb"), king: try kind("king"), baton: try kind("baton"), stake: try kind("stake"),
      realWeights: wire.tune.realWeights > 0, batonEnd: wire.tune.batonEnd > 0, batonRim: wire.tune.batonRim,
      bevel: wire.tune.bevel > 0, bevelSize: wire.tune.bevelSize, rimPoints: wire.tune.rimPoints,
      stakeHeight: wire.stakeHeight, stakeRadius: wire.stakeRadius, surfaces: wire.surfaces ?? [:])
  }

  private struct Wire: Decodable {
    struct K: Decodable {
      let shape: String
      let hx, hy, hz, hl, r, length, mass, bevel, rim: Double
      let isStatic: Bool
      enum CodingKeys: String, CodingKey {
        case shape, hx, hy, hz, hl, r, length, mass, bevel, rim
        case isStatic = "static"
      }
    }
    struct Tune: Decodable {
      let realWeights, batonEnd, bevel: Double
      let batonRim, bevelSize: Double
      let rimPoints: Int
    }
    let kinds: [String: K]
    let tune: Tune
    let stakeHeight, stakeRadius: Double
    let surfaces: [String: [String: Double]]?
  }

  // Each kind's template (body.kinds), its mass by body.massOf and the bevel and rim a new
  // body of it gets (body.new, which applies the tune's switches), as JSON.
  private static let chunk = """
    function __kubbPieceSpecs()
      local body, json = tw.body, tw.web.json
      local kinds = {}
      for _, name in ipairs { "kubb", "king", "baton", "stake" } do
        local k = body.kinds[name]
        local b = body.new(name)
        kinds[name] = {
          shape = (k.shape == body.BOX) and "box" or "capsule",
          hx = k.hx or 0, hy = k.hy or 0, hz = k.hz or 0,
          hl = k.hl or 0, r = k.r or 0, length = k.length or 0,
          mass = body.massOf(name, k), static = k.static and true or false,
          bevel = b.bevel or 0, rim = b.rim or 0,
        }
      end
      local t = body.tune
      local surfaces = {}
      for id, set in pairs(tw.world.surfaces or {}) do
        local numbers = {}
        for k, v in pairs(set) do
          if type(v) == "number" then numbers[k] = v end
        end
        surfaces[id] = numbers
      end
      return json.encode {
        surfaces = surfaces,
        kinds = kinds,
        tune = { realWeights = t.realWeights, batonEnd = t.batonEnd, batonRim = t.batonRim,
          bevel = t.bevel, bevelSize = t.bevelSize, rimPoints = t.rimPoints },
        stakeHeight = tw.world.tune.stakeHeight,
        stakeRadius = tw.pitch.stakeRadius,
      }
    end
    """
}
