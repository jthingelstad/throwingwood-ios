import Foundation
import Testing

@testable import KubbPitch

// /versions.json (the web's docs/VERSIONS.md) read by this build: each state from a
// stubbed file, a missing or malformed file changing nothing, and a few asks a day at
// most. No test reaches the network: every fetch is a stub.
@MainActor @Suite struct AppUpdateTests {
  nonisolated static func file(
    appStore: String = "1.1.0", onlinePlay: String? = "1.0.0", supported: String? = nil, schema: Int = 1
  ) -> Data {
    func field(_ v: String?) -> String { v.map { "\"\($0)\"" } ?? "null" }
    return Data(
      """
      {"schema":\(schema),"ios":{"appStore":"\(appStore)","onlinePlay":\(field(onlinePlay)),"supported":\(field(supported))},\
      "web":{"version":"1.8.1","engines":["1.5.0","1.4.2","1.0.0"]}}
      """.utf8)
  }
  nonisolated static func versions(_ data: Data) -> AppVersions { AppVersions.parse(data)! }

  @Test func theSitesFileReads() {
    let v = Self.versions(Self.file())
    #expect(v.appStore == AppVersion("1.1.0"))
    #expect(v.onlinePlay == AppVersion("1.0.0"))
    #expect(v.supported == nil)
  }

  @Test func eachStateFromTheFile() {
    func state(_ app: String, _ data: Data) -> UpdateState { .of(app: app, versions: Self.versions(data)) }
    // the App Store's own version, and a TestFlight build newer than it: nothing to say
    #expect(state("1.1.0", Self.file()) == .current)
    #expect(state("1.2.0", Self.file()) == .current)
    // an older build: a quiet line on home
    #expect(state("1.0.0", Self.file()) == .available)
    #expect(state("1.1.0", Self.file(appStore: "1.1.1")) == .available)
    #expect(state("1.9.0", Self.file(appStore: "1.10.0")) == .available)
    // older than the oldest that plays online: online play is held
    #expect(state("1.0.0", Self.file(onlinePlay: "1.1.0")) == .updateToPlayOnline)
    #expect(state("1.1.0", Self.file(onlinePlay: "1.1.0")) == .current)
    // older than the oldest supported (set only by the owner): the launch card
    #expect(state("1.0.0", Self.file(onlinePlay: "1.1.0", supported: "1.1.0")) == .updateToKeepPlaying)
    #expect(state("1.1.0", Self.file(onlinePlay: "1.1.0", supported: "1.1.0")) == .current)
    // null floors hold nothing back
    #expect(state("0.1.0", Self.file(onlinePlay: nil, supported: nil)) == .available)
    #expect(UpdateState.updateToPlayOnline.blocksOnline && UpdateState.updateToKeepPlaying.blocksOnline)
    #expect(!UpdateState.available.blocksOnline && !UpdateState.current.blocksOnline)
  }

  @Test func aMissingOrMalformedFileChangesNothing() {
    // no file, and an app version that is not one, are `current`
    #expect(UpdateState.of(app: "1.0.0", versions: nil) == .current)
    #expect(UpdateState.of(app: "1.0", versions: Self.versions(Self.file(supported: "1.1.0"))) == .current)
    let bad: [Data] = [
      Data(),
      Data("not json".utf8),
      Data("[]".utf8),
      Data(#"{"ios":{"appStore":"1.1.0"}}"#.utf8),  // no schema
      Self.file(schema: 2),  // a schema this build does not know
      Data(#"{"schema":true,"ios":{"appStore":"1.1.0"}}"#.utf8),
      Data(#"{"schema":"1","ios":{"appStore":"1.1.0"}}"#.utf8),
      Data(#"{"schema":1}"#.utf8),
      Self.file(appStore: "1.1"),
      Self.file(appStore: "v1.1.0"),
      Self.file(appStore: "1.1.0-beta"),
      Self.file(onlinePlay: "soon"),
      Data(#"{"schema":1,"ios":{"appStore":"1.1.0","onlinePlay":110}}"#.utf8),
      // never sent to a version the App Store does not have
      Self.file(appStore: "1.1.0", onlinePlay: "1.2.0"),
      Self.file(appStore: "1.1.0", supported: "1.2.0"),
      Data(repeating: 0x20, count: AppVersions.maxBytes + 1),
    ]
    for data in bad { #expect(AppVersions.parse(data) == nil, "\(String(decoding: data.prefix(80), as: UTF8.self))") }
    // fields it does not know are left alone; missing floors are no floors
    let more = Data(#"{"schema":1,"ios":{"appStore":"1.1.0","later":"x"},"android":{}}"#.utf8)
    #expect(AppVersions.parse(more) == AppVersions(appStore: AppVersion("1.1.0")!))
  }

  @Test func versionsCompareByPart() {
    #expect(AppVersion("1.10.0")! > AppVersion("1.9.9")!)
    #expect(AppVersion("2.0.0")! > AppVersion("1.99.99")!)
    #expect(AppVersion("1.2.0") == AppVersion("1.2.0"))
    for text in ["", "1", "1.2", "1.2.3.4", "1..2", "a.b.c", "1.2.-3", " 1.2.3", "١.٢.٣"] {
      #expect(AppVersion(text) == nil, "\(text)")
    }
  }

  /// A store of its own, a clock and a stubbed site.
  final class Site: @unchecked Sendable {
    var answer: Result<Data, Error> = .success(AppUpdateTests.file())
    var asks = 0
    var urls: [URL] = []
  }
  func check(app: String = "1.0.0", site: Site, store: UserDefaults, clock: @escaping () -> Date) -> UpdateCheck {
    UpdateCheck(
      url: URL(string: "http://127.0.0.1:4322/versions.json")!, app: app, store: store,
      fetch: { url in
        site.asks += 1
        site.urls.append(url)
        return try site.answer.get()
      }, now: clock)
  }
  func freshStore() -> UserDefaults {
    let name = "AppUpdateTests.\(UUID().uuidString)"
    let d = UserDefaults(suiteName: name)!
    d.removePersistentDomain(forName: name)
    return d
  }

  @Test func asksAFewTimesADayAndKeepsTheLastGoodAnswer() async {
    let site = Site()
    let store = freshStore()
    var t = Date(timeIntervalSince1970: 1_800_000_000)
    let c = check(site: site, store: store, clock: { t })
    var told: [UpdateState] = []
    c.onChange = { told.append($0) }
    #expect(c.state == .current)
    #expect(await c.ask())
    #expect(c.state == .available)
    #expect(told == [.available])
    #expect(site.urls == [URL(string: "http://127.0.0.1:4322/versions.json")!])
    // launch, PLAY ONLINE and a return to the app soon after: no more asks
    t += 60
    #expect(await !c.ask())
    t += UpdateCheck.every - 120
    #expect(await !c.ask())
    #expect(site.asks == 1)
    // hours later it asks again
    t += 120
    site.answer = .success(Self.file(onlinePlay: "1.1.0"))
    #expect(await c.ask())
    #expect(c.state == .updateToPlayOnline)
    #expect(told == [.available, .updateToPlayOnline])
    // the next launch reads what was kept, before and without asking (offline)
    let later = check(site: site, store: store, clock: { t })
    #expect(later.state == .updateToPlayOnline)
  }

  @Test func aFailedOrMalformedAskChangesNothing() async {
    let site = Site()
    let store = freshStore()
    var t = Date(timeIntervalSince1970: 1_800_000_000)
    let c = check(site: site, store: store, clock: { t })
    #expect(await c.ask())
    #expect(c.state == .available)
    // hours on, offline: what was shown stays, and it tries again only after a while
    t += UpdateCheck.every
    site.answer = .failure(URLError(.notConnectedToInternet))
    #expect(await c.ask())
    #expect(c.state == .available)
    t += 60
    #expect(await !c.ask())
    // then a broken file: still nothing changes, and nothing broken is kept
    t += UpdateCheck.retry
    site.answer = .success(Data("<html>".utf8))
    #expect(await c.ask())
    #expect(c.state == .available)
    #expect(check(site: site, store: store, clock: { t }).state == .available)
    #expect(site.asks == 3)
  }

  @Test func noFileEverMeansNothingToSay() async {
    let site = Site()
    site.answer = .failure(URLError(.cannotFindHost))
    let c = check(app: "0.1.0", site: site, store: freshStore(), clock: Date.init)
    #expect(await c.ask())
    #expect(c.state == .current)
    #expect(c.versions == nil)
  }

  @Test func aClockSetBackAsksAgain() async {
    let site = Site()
    var t = Date(timeIntervalSince1970: 1_800_000_000)
    let c = check(site: site, store: freshStore(), clock: { t })
    #expect(await c.ask())
    t -= 24 * 60 * 60
    #expect(await c.ask())
    #expect(site.asks == 2)
  }
}
