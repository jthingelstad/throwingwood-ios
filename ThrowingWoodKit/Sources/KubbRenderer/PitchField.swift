import Foundation

/// The pitch's painted lines and its stakes, read from the engine (`wood.field`, engine
/// 1.13.8: core/field, the web's lineSegments), so no client types the pitch's size: the
/// sidelines, the baselines, the centre line's dashes, then the advantage line's dashes
/// and a Kid match's dots when there are any. World metres, x across, y from Team A's
/// baseline. Read from the private engine that serves `wood.sets` (`WoodEngine`), once for
/// each pair of lines asked for. A Kid line is read from the oldest carried engine
/// (`WoodEngine.oldest`, 1.13): only a 2.0 host's Kid pitch has one, and engine 2.1.1
/// draws none.
public struct PitchField: Sendable, Equatable {
  public struct Line: Sendable, Equatable {
    public let x0, y0, x1, y1: Double
  }
  public let halfWidth, length, center, lineWidth, stakeRadius, stakeHeight: Double
  public let lines: [Line]
  public let stakes: [(x: Double, y: Double)]

  public static func == (a: PitchField, b: PitchField) -> Bool {
    a.lines == b.lines && a.halfWidth == b.halfWidth && a.length == b.length
      && a.stakes.elementsEqual(b.stakes) { $0.x == $1.x && $0.y == $1.y }
  }

  /// The pitch with no advantage or Kid line: the pitch as the engine sizes it, before
  /// any match.
  public static let plain = field(advantageY: nil, kidY: nil)

  /// The lines for these advantage and Kid lines (m from Team A's baseline).
  public static func field(advantageY: Double?, kidY: Double?) -> PitchField {
    let key = Key(advantageY: advantageY, kidY: kidY)
    lock.lock()
    defer { lock.unlock() }
    if let hit = cache[key] { return hit }
    var arg: [String: String] = [:]
    if let advantageY { arg["advantageY"] = String(advantageY) }
    if let kidY { arg["kidY"] = String(kidY) }
    let field = read(arg, from: kidY == nil ? .shared : (WoodEngine.oldest ?? .shared)) ?? fallback
    if cache.count > 32 { cache.removeAll() }
    cache[key] = field
    return field
  }

  private struct Key: Hashable { let advantageY, kidY: Double? }
  private nonisolated(unsafe) static var cache: [Key: PitchField] = [:]
  private static let lock = NSLock()

  private struct Wire: Decodable {
    struct Stake: Decodable { let x, y: Double }
    let halfWidth, length, center, lineWidth, stakeRadius, stakeHeight: Double
    let lines: [[Double]]
    let stakes: [Stake]
  }

  private static func read(_ arg: [String: String], from wood: WoodEngine) -> PitchField? {
    guard let json = try? wood.call("wood.field", arg),
      let w = try? JSONDecoder().decode(Wire.self, from: Data(json.utf8))
    else { return nil }
    return PitchField(
      halfWidth: w.halfWidth, length: w.length, center: w.center, lineWidth: w.lineWidth,
      stakeRadius: w.stakeRadius, stakeHeight: w.stakeHeight,
      lines: w.lines.compactMap { $0.count == 4 ? Line(x0: $0[0], y0: $0[1], x1: $0[2], y1: $0[3]) : nil },
      stakes: w.stakes.map { ($0.x, $0.y) })
  }

  /// Only if the engine cannot answer (a bug): the pitch's outline, so a frame still draws.
  private static let fallback = PitchField(
    halfWidth: 2.5, length: 8, center: 4, lineWidth: 0.012, stakeRadius: 0.019, stakeHeight: 0.15,
    lines: [
      Line(x0: -2.5, y0: 0, x1: -2.5, y1: 8), Line(x0: 2.5, y0: 0, x1: 2.5, y1: 8),
      Line(x0: -2.5, y0: 0, x1: 2.5, y1: 0), Line(x0: -2.5, y0: 8, x1: 2.5, y1: 8),
    ],
    stakes: [])
}
