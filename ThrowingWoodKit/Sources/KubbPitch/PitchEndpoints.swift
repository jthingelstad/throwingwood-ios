import Foundation

/// Where the app plays online and what it calls, one value each.
///
/// - `server`: the pitch server, whose `/ws?pitch=<code>` is one pitch's socket and
///   whose `/open` is the open games list. Production is the pitch Worker's address,
///   `pitch.throwingwood.workers.dev` since 2026-12-04 (the web's
///   backend/pitch-server/README.md "Two addresses"). Builds up to 1.11 carry the older
///   `throwingwood-pitches.throwingwood.workers.dev`, which reaches the same pitches and
///   stays up while they are in use. If it moves, change it here.
/// - `api`: the HTTPS calls that are not live play (report, replay, reel, share).
/// - `site`: where reels are served.
/// - `game`: the game's own host, where the app opens a game's replay (WATCH in Your
///   online games). A game's shared link is always production's (`PitchLink`).
///
/// A debug build takes `PITCH_SERVER_URL`, `PITCH_API_URL` and `REELS_URL` from the
/// environment (a scheme's arguments), so it can play against a local pitch server
/// (`wrangler dev` on 127.0.0.1). A simulator build with none set uses 127.0.0.1:
/// `PITCH_DEV_PORT` (8797) for the pitch server, `API_DEV_PORT` (8798) for the API and
/// `REELS_DEV_PORT` (4322, the web's `npm run preview`) for reels and the game's pages
/// (`GAME_URL` overrides the last). Never production
/// while testing.
public enum PitchEndpoints {
  static let productionServer = URL(string: "wss://pitch.throwingwood.workers.dev")!
  static let productionAPI = URL(string: "https://throwingwood.com/api/")!
  static let productionSite = URL(string: "https://throwingwood.com")!
  static let productionGame = URL(string: "https://play.throwingwood.com")!
  /// The app's App Store page (app id 6836326990, public): where UPDATE goes.
  public static let appStore = URL(string: "https://apps.apple.com/app/id6836326990")!
  /// What is current (the web's docs/VERSIONS.md): the site's /versions.json, on this
  /// machine's preview on the simulator, as reels are.
  public static var versions: URL { site.appending(path: "versions.json") }

  public static var server: URL {
    if let url = debugOverride("PITCH_SERVER_URL") { return url }
    #if targetEnvironment(simulator)
      return URL(string: "ws://127.0.0.1:\(port("PITCH_DEV_PORT", 8797))")!
    #else
      return productionServer
    #endif
  }
  public static var api: URL {
    if let url = debugOverride("PITCH_API_URL") { return url }
    #if targetEnvironment(simulator)
      return URL(string: "http://127.0.0.1:\(port("API_DEV_PORT", 8798))/api/")!
    #else
      return productionAPI
    #endif
  }
  public static var site: URL {
    if let url = debugOverride("REELS_URL") { return url }
    #if targetEnvironment(simulator)
      return URL(string: "http://127.0.0.1:\(port("REELS_DEV_PORT", 4322))")!
    #else
      return productionSite
    #endif
  }

  public static var game: URL {
    if let url = debugOverride("GAME_URL") { return url }
    #if targetEnvironment(simulator)
      return URL(string: "http://127.0.0.1:\(port("REELS_DEV_PORT", 4322))")!
    #else
      return productionGame
    #endif
  }

  private static func port(_ name: String, _ fallback: UInt16) -> UInt16 {
    UInt16(ProcessInfo.processInfo.environment[name] ?? "") ?? fallback
  }
  private static func debugOverride(_ name: String) -> URL? {
    #if DEBUG
      guard let text = ProcessInfo.processInfo.environment[name], let url = URL(string: text),
        url.scheme != nil
      else { return nil }
      return url
    #else
      return nil
    #endif
  }
}
