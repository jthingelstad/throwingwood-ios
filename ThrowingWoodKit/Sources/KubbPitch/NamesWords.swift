import Foundation
import KubbEngine

/// The site's served name words (the web's docs/VERSIONS.md "/names-words.json", "What
/// the Apple apps mirror"): fetched as /versions.json is, a plain GET in an ephemeral
/// session, no cookies, 10 s, 200 only, at most 256 KB, at launch and on coming back to
/// the front once the words last read are 6 hours old (30 minutes after a failed ask).
/// The last good text is kept on the device and given to the engines at launch, before
/// the fetch answers (`ServedNames`). Only this fetch gives words: never a pitch, a peer
/// or a match. A failed fetch, a text that is not a JSON object, or words an engine
/// refuses change nothing, and nothing is shown.
@MainActor public final class NamesWordsCheck {
  public typealias Fetch = @Sendable (URL) async throws -> Data
  public static let maxBytes = 256 * 1024
  static let keptKey = "names.words"
  static let askedKey = "names.askedAt"
  static let answeredKey = "names.answeredAt"

  public let url: URL
  private let store: UserDefaults
  private let fetch: Fetch
  private let now: () -> Date
  private let take: @MainActor (String) -> Bool
  private var asking = false
  private var gaveKept = false

  /// The app's, one for every screen model (an iPad's game and its pitch display share it).
  public static let shared = NamesWordsCheck()

  /// `take` hands the text to the engines (ServedNames.give), true when they took it.
  public init(
    url: URL = PitchEndpoints.namesWords, store: UserDefaults = .standard,
    fetch: @escaping Fetch = NamesWordsCheck.plainGet, now: @escaping () -> Date = Date.init,
    take: @escaping @MainActor (String) -> Bool = { ServedNames.give($0) }
  ) {
    self.url = url
    self.store = store
    self.fetch = fetch
    self.now = now
    self.take = take
  }

  /// The kept text, given to the engines now (at launch, before any is asked).
  public func giveKept() {
    guard !gaveKept else { return }
    gaveKept = true
    guard let text = store.string(forKey: Self.keptKey), Self.isObject(text) else { return }
    if !take(text) { store.removeObject(forKey: Self.keptKey) }
  }

  /// Asks the site when it is time to. True when it asked.
  @discardableResult public func ask() async -> Bool {
    let t = now().timeIntervalSince1970
    let answered = store.double(forKey: Self.answeredKey)
    let asked = store.double(forKey: Self.askedKey)
    let fresh = answered > 0 && t - answered >= 0 && t - answered < UpdateCheck.every
    let recent = asked > 0 && t - asked >= 0 && t - asked < UpdateCheck.retry
    guard !asking, !fresh, !recent else { return false }
    asking = true
    defer { asking = false }
    store.set(t, forKey: Self.askedKey)
    guard let data = try? await fetch(url), data.count <= Self.maxBytes,
      let text = String(data: data, encoding: .utf8), Self.isObject(text), take(text)
    else { return true }
    store.set(text, forKey: Self.keptKey)
    store.set(t, forKey: Self.answeredKey)
    return true
  }

  static func isObject(_ text: String) -> Bool {
    (try? JSONSerialization.jsonObject(with: Data(text.utf8))) is [String: Any]
  }

  public static let plainGet: Fetch = { url in try await UpdateCheck.get(url, maxBytes: maxBytes) }
}
