import Foundation

// Telling the player to update (the owner, 2026-11-28: "we should make sure that Throwing
// Wood is able to push users to update so we can push old Kubb Engines out ASAP"). The
// site says which versions are current in one small file, /versions.json (the web
// repository's docs/VERSIONS.md, its contract); this build reads it at launch and on PLAY
// ONLINE, at most every few hours, and fails silently. docs/ONLINE.md "Telling a player
// to update".

/// A "1.2.0" version, compared part by part.
public struct AppVersion: Comparable, Hashable, Sendable, CustomStringConvertible {
  public let major: Int, minor: Int, patch: Int
  /// "1.2.0" only: three parts of digits. Anything else is no version.
  public init?(_ text: String) {
    let parts = text.split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 3,
      parts.allSatisfy({ !$0.isEmpty && $0.count <= 6 && $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }),
      let a = Int(parts[0]), let b = Int(parts[1]), let c = Int(parts[2])
    else { return nil }
    (major, minor, patch) = (a, b, c)
  }
  public static func < (l: AppVersion, r: AppVersion) -> Bool {
    (l.major, l.minor, l.patch) < (r.major, r.minor, r.patch)
  }
  public var description: String { "\(major).\(minor).\(patch)" }
}

/// What /versions.json says of the iPhone app (its `ios`): the newest version in the App
/// Store, the oldest that may play online, and the oldest that may be played at all.
public struct AppVersions: Equatable, Sendable {
  public let appStore: AppVersion
  public let onlinePlay: AppVersion?
  public let supported: AppVersion?

  public init(appStore: AppVersion, onlinePlay: AppVersion? = nil, supported: AppVersion? = nil) {
    self.appStore = appStore
    self.onlinePlay = onlinePlay
    self.supported = supported
  }

  /// The file's version this build reads (docs/VERSIONS.md `schema`).
  public static let schema = 1
  /// A file larger than this is not the site's.
  public static let maxBytes = 16 * 1024

  /// The file as the site serves it, or nil for anything this build cannot trust: not
  /// JSON, another `schema`, a version that is not "1.2.3", or one an app would be sent
  /// to that is newer than the App Store's (a player is never told to update to a version
  /// they cannot get). Fields it does not know are left alone. nil changes nothing.
  public static func parse(_ data: Data) -> AppVersions? {
    struct File: Decodable {
      let schema: Int
      let ios: IOS
    }
    struct IOS: Decodable {
      let appStore: String
      let onlinePlay: String?
      let supported: String?
    }
    guard data.count <= maxBytes, let file = try? JSONDecoder().decode(File.self, from: data),
      file.schema == Self.schema, let store = AppVersion(file.ios.appStore)
    else { return nil }
    var floors: [AppVersion?] = []
    for text in [file.ios.onlinePlay, file.ios.supported] {
      guard let text else {
        floors.append(nil)
        continue
      }
      guard let v = AppVersion(text), v <= store else { return nil }
      floors.append(v)
    }
    return AppVersions(appStore: store, onlinePlay: floors[0], supported: floors[1])
  }
}

/// What this build tells its player, calmest first.
public enum UpdateState: Equatable, Sendable {
  /// Nothing to say: this build is the App Store's or newer (a TestFlight build), or the
  /// file is missing or could not be read.
  case current
  /// A newer version is in the App Store: a quiet line on home, never in the way of play.
  case available
  /// Older than the oldest that plays online: online play is one card; the computer and
  /// practice play on.
  case updateToPlayOnline
  /// Older than the oldest supported at all (only if the owner sets it, off by default):
  /// one card on launch.
  case updateToKeepPlaying

  /// This build (`app`, its CFBundleShortVersionString) against the file. An app version
  /// that is not "1.2.3", or no file, is `current`.
  public static func of(app: String, versions: AppVersions?) -> UpdateState {
    guard let versions, let mine = AppVersion(app) else { return .current }
    if let floor = versions.supported, mine < floor { return .updateToKeepPlaying }
    if let floor = versions.onlinePlay, mine < floor { return .updateToPlayOnline }
    if mine < versions.appStore { return .available }
    return .current
  }

  /// Online play is held behind the update card.
  public var blocksOnline: Bool { self == .updateToPlayOnline || self == .updateToKeepPlaying }
}

/// Asks the site for /versions.json, at launch and on PLAY ONLINE, at most once every
/// `every` after an answer it could read (and `retry` after one it could not), keeping
/// the last good answer on the device so a launch offline says what the last one said.
/// A missing, malformed or unreachable file changes nothing. The ask is a plain GET with
/// no cookies, no cache and nothing about the player or the device.
@MainActor public final class UpdateCheck {
  public typealias Fetch = @Sendable (URL) async throws -> Data

  /// About four asks a day at most.
  public static let every: TimeInterval = 6 * 60 * 60
  /// After an ask that failed (offline, or a file it could not read).
  public static let retry: TimeInterval = 30 * 60
  static let keptKey = "update.versions"
  static let askedKey = "update.askedAt"
  static let answeredKey = "update.answeredAt"

  public let url: URL
  public let app: String
  public private(set) var versions: AppVersions?
  public var state: UpdateState { .of(app: app, versions: versions) }
  /// Called on the main actor when `state` changes.
  public var onChange: ((UpdateState) -> Void)?

  private let store: UserDefaults
  private let fetch: Fetch
  private let now: () -> Date
  private var asking = false

  public init(
    url: URL, app: String, store: UserDefaults = .standard, fetch: @escaping Fetch = UpdateCheck.plainGet,
    now: @escaping () -> Date = Date.init
  ) {
    self.url = url
    self.app = app
    self.store = store
    self.fetch = fetch
    self.now = now
    versions = store.data(forKey: Self.keptKey).flatMap(AppVersions.parse)
  }

  /// Asks the site now when it is time to; quietly does nothing otherwise, or on any
  /// failure. Returns whether it asked.
  @discardableResult public func ask() async -> Bool {
    let t = now().timeIntervalSince1970
    let answered = store.double(forKey: Self.answeredKey)
    let asked = store.double(forKey: Self.askedKey)
    // a clock set back makes every gap negative: ask again then
    let fresh = answered > 0 && t - answered >= 0 && t - answered < Self.every
    let recent = asked > 0 && t - asked >= 0 && t - asked < Self.retry
    guard !asking, !fresh, !recent else { return false }
    asking = true
    defer { asking = false }
    store.set(t, forKey: Self.askedKey)
    guard let data = try? await fetch(url), let read = AppVersions.parse(data) else { return true }
    store.set(data, forKey: Self.keptKey)
    store.set(t, forKey: Self.answeredKey)
    let before = state
    versions = read
    if state != before { onChange?(state) }
    return true
  }

  /// The site's file, fetched as plainly as a file can be: an ephemeral session (no
  /// cookies, no cache, no credentials), a GET, 10 s, 200 only, 16 KB at most.
  public static let plainGet: Fetch = { url in
    let config = URLSessionConfiguration.ephemeral
    config.requestCachePolicy = .reloadIgnoringLocalCacheData
    config.httpShouldSetCookies = false
    config.httpCookieAcceptPolicy = .never
    config.urlCache = nil
    config.timeoutIntervalForRequest = 10
    config.timeoutIntervalForResource = 15
    let session = URLSession(configuration: config)
    defer { session.finishTasksAndInvalidate() }
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    let (data, response) = try await session.data(for: request)
    guard (response as? HTTPURLResponse)?.statusCode == 200, data.count <= AppVersions.maxBytes else {
      throw URLError(.badServerResponse)
    }
    return data
  }
}
