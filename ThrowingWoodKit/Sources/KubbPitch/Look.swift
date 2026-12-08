import Foundation

/// The site's served look (the web's docs/VERSIONS.md "/look.json"), fetched as the name
/// words are (NamesWordsCheck): a plain GET in an ephemeral session, no cookies, 10 s, 200
/// only, at most 64 KB, at launch and on coming back to the front once the look last read
/// is 6 hours old (30 minutes after a failed ask). A look the engine would take is kept for
/// the next launch (KubbRenderer ServedLook); anything else changes nothing, and nothing is shown.
@MainActor public final class LookCheck {
  public typealias Fetch = @Sendable (URL) async throws -> Data
  /// the most text the engine reads (look.TEXT_MAX)
  nonisolated public static let maxBytes = 64 * 1024
  /// where the last good look is kept (KubbRenderer ServedLook gives it to the engine)
  nonisolated public static let keptKey = "look.served"
  static let askedKey = "look.askedAt"
  static let answeredKey = "look.answeredAt"

  public let url: URL
  private let store: UserDefaults
  private let fetch: Fetch
  private let now: () -> Date
  private let takes: @MainActor (String) -> Bool
  private var asking = false

  /// `takes` says whether the engine would take the text (KubbRenderer's ServedLook.takes,
  /// which also gives the app's `shared`).
  public init(
    url: URL = PitchEndpoints.look, store: UserDefaults = .standard,
    fetch: @escaping Fetch = LookCheck.plainGet, now: @escaping () -> Date = Date.init,
    takes: @escaping @MainActor (String) -> Bool
  ) {
    self.url = url
    self.store = store
    self.fetch = fetch
    self.now = now
    self.takes = takes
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
      let text = String(data: data, encoding: .utf8), takes(text)
    else { return true }
    store.set(text, forKey: Self.keptKey)
    store.set(t, forKey: Self.answeredKey)
    return true
  }

  public static let plainGet: Fetch = { url in try await UpdateCheck.get(url, maxBytes: maxBytes) }
}
