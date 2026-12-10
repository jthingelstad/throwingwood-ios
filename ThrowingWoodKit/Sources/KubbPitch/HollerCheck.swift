import Foundation

/// The site's served hollers' list (the web's docs/VERSIONS.md "/hollers.json"), fetched as
/// the look and the name words are (LookCheck, NamesWordsCheck): a plain GET in an
/// ephemeral session, no cookies, 10 s, 200 only, at most 64 KB, at launch and on coming
/// back to the front once the list last read is 6 hours old (30 minutes after a failed
/// ask). The last good text is kept on the device and held at launch, before the fetch
/// answers (`giveKept`). A failed fetch, or a text that is not exactly the list's shape
/// (`HollerList(json:)`), changes nothing: the list held stays (the bundled one until a
/// good one comes), and nothing is shown.
@MainActor public final class HollerCheck {
  public typealias Fetch = @Sendable (URL) async throws -> Data
  static let keptKey = "hollers.served"
  static let askedKey = "hollers.askedAt"
  static let answeredKey = "hollers.answeredAt"

  public let url: URL
  private let store: UserDefaults
  private let fetch: Fetch
  private let now: () -> Date
  private let take: @MainActor (HollerList) -> Void
  private var asking = false
  private var gaveKept = false

  /// The app's, one for every screen model.
  public static let shared = HollerCheck()

  /// `take` holds a good list for every screen (`Holler.hold`).
  public init(
    url: URL = PitchEndpoints.hollers, store: UserDefaults = .standard,
    fetch: @escaping Fetch = HollerCheck.plainGet, now: @escaping () -> Date = Date.init,
    take: @escaping @MainActor (HollerList) -> Void = { Holler.hold($0) }
  ) {
    self.url = url
    self.store = store
    self.fetch = fetch
    self.now = now
    self.take = take
  }

  /// The kept list, held now (at launch, before any is asked).
  public func giveKept() {
    guard !gaveKept else { return }
    gaveKept = true
    guard let text = store.string(forKey: Self.keptKey) else { return }
    if let list = HollerList(json: text) { take(list) } else { store.removeObject(forKey: Self.keptKey) }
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
    guard let data = try? await fetch(url), data.count <= HollerList.maxBytes,
      let text = String(data: data, encoding: .utf8), let list = HollerList(json: text)
    else { return true }
    take(list)
    store.set(text, forKey: Self.keptKey)
    store.set(t, forKey: Self.answeredKey)
    return true
  }

  public static let plainGet: Fetch = { url in try await UpdateCheck.get(url, maxBytes: HollerList.maxBytes) }
}
