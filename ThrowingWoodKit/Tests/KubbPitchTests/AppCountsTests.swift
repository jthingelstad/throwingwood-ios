import Foundation
import Testing

@testable import KubbPitch

// The anonymous counts (docs/ANALYTICS.md): batching, the collector's limits, the daily
// key, the platform spellings, the gate that keeps Debug, tests and the simulator silent,
// and that only the fixed lists' names can go. No test reaches the network: every counter
// here sends to a stub, and the app's own is off in a test run.
@MainActor @Suite struct AppCountsTests {
  /// A stub that keeps what it is handed and sends nothing.
  final class Sent: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [URLRequest] = []
    var requests: [URLRequest] { lock.withLock { kept } }
    func keep(_ r: URLRequest) { lock.withLock { kept.append(r) } }
  }

  final class Clock {
    var now: Date
    init(_ now: Date) { self.now = now }
  }

  static let noon = ISO8601DateFormatter().date(from: "2026-12-02T12:00:00Z")!

  func counter(enabled: Bool = true, platform: CountPlatform = .iOS, clock: Clock, sent: Sent) -> AppCounter {
    AppCounter(
      enabled: enabled, platform: platform, appVersion: "1.7.0",
      collector: URL(string: "https://collector.invalid/app/test")!, now: { clock.now },
      send: { sent.keep($0) })
  }

  struct Body: Decodable {
    struct Event: Decodable, Equatable {
      let kind, name: String
      let count: Int
    }
    let platform, app_version, client_key: String
    let events: [Event]
  }
  func decode(_ r: URLRequest) throws -> Body { try JSONDecoder().decode(Body.self, from: r.httpBody!) }

  @Test func countsAddUpAndGoAsOneBatch() throws {
    let clock = Clock(Self.noon)
    let c = counter(clock: clock, sent: Sent())
    c.count(.screen(.home))
    c.count(.screen(.home))
    c.count(.action(.matchStartedSolo))
    c.count(.screen(.solo))
    let requests = c.flush()
    #expect(requests.count == 1)
    let r = requests[0]
    #expect(r.httpMethod == "POST")
    #expect(r.value(forHTTPHeaderField: "Content-Type") == "application/json")
    #expect(r.timeoutInterval <= 10)
    let body = try decode(r)
    #expect(body.platform == "iOS")
    #expect(body.app_version == "1.7.0")
    #expect(
      body.events == [
        .init(kind: "action", name: "match_started_solo", count: 1),
        .init(kind: "screen", name: "/home", count: 2),
        .init(kind: "screen", name: "/solo", count: 1),
      ])
    // sent once and forgotten: a second flush has nothing, and nothing is kept to retry
    #expect(c.flush().isEmpty)
  }

  @Test func theBodyHasExactlyTheCollectorsFields() throws {
    let c = counter(clock: Clock(Self.noon), sent: Sent())
    c.count(.action(.pitchCreated))
    let json = try JSONSerialization.jsonObject(with: c.flush()[0].httpBody!) as! [String: Any]
    #expect(Set(json.keys) == ["platform", "app_version", "client_key", "events"])
    let event = (json["events"] as! [[String: Any]])[0]
    #expect(Set(event.keys) == ["kind", "name", "count"])
  }

  @Test func itGoesByItselfOnlyAfterAFewMinutes() {
    let clock = Clock(Self.noon)
    let sent = Sent()
    let c = counter(clock: clock, sent: sent)
    c.count(.screen(.home))
    clock.now += AppCounter.flushEvery - 1
    c.count(.screen(.practice))
    #expect(c.pending.count == 2)  // still adding up
    clock.now += 1
    c.count(.screen(.settings))  // the interval has passed: this count goes with the rest
    #expect(c.pending.isEmpty)
  }

  @Test func everyListMemberFitsOneRequestWellUnderTheLimits() throws {
    let c = counter(clock: Clock(Self.noon), sent: Sent())
    for s in CountedScreen.allCases { c.count(.screen(s)) }
    for a in CountedAction.allCases { c.count(.action(a)) }
    let requests = c.flush()
    #expect(requests.count == 1)
    #expect(requests[0].httpBody!.count < AppCounter.maxBytes)
    #expect(try decode(requests[0]).events.count == CountedScreen.allCases.count + CountedAction.allCases.count)
  }

  @Test func moreThanAHundredEventsSplitAndEachBodyStaysSmall() throws {
    let events = (0..<250).map { (kind: "action", name: String(repeating: "x", count: 40) + "\($0)", count: 1) }
    let requests = AppCounter.requests(
      events: events, platform: .iOS, appVersion: "1.7.0", key: UUID().uuidString,
      collector: URL(string: "https://collector.invalid/")!)
    #expect(requests.map { try! decode($0).events.count } == [100, 100, 50])
    #expect(requests.allSatisfy { $0.httpBody!.count <= AppCounter.maxBytes })
    #expect(AppCounter.maxEvents == 100)
    #expect(AppCounter.maxBytes < 32 * 1024)
  }

  @Test func aBodyOverTheSizeIsDroppedNotSent() {
    let events = [(kind: "action", name: String(repeating: "x", count: AppCounter.maxBytes), count: 1)]
    let requests = AppCounter.requests(
      events: events, platform: .iOS, appVersion: "1.7.0", key: "k",
      collector: URL(string: "https://collector.invalid/")!)
    #expect(requests.isEmpty)
  }

  @Test func aCountIsClampedToTheCollectorsMaximum() throws {
    let c = counter(clock: Clock(Self.noon), sent: Sent())
    for _ in 0..<(AppCounter.maxCount + 5) { c.count(.screen(.home)) }
    #expect(try decode(c.flush()[0]).events[0].count == AppCounter.maxCount)
  }

  @Test func theDailyKeyHoldsForAUTCDayAndChangesAtMidnight() throws {
    let clock = Clock(ISO8601DateFormatter().date(from: "2026-12-02T23:59:58Z")!)
    let c = counter(clock: clock, sent: Sent())
    c.count(.screen(.home))
    let first = try decode(c.flush()[0]).client_key
    #expect(UUID(uuidString: first) != nil)
    clock.now += 1  // 23:59:59 UTC: the same day
    c.count(.screen(.home))
    #expect(try decode(c.flush()[0]).client_key == first)
    clock.now += 1  // 00:00:00 UTC: a new day, a new key
    c.count(.screen(.home))
    let next = try decode(c.flush()[0]).client_key
    #expect(next != first)
    #expect(UUID(uuidString: next) != nil)
    #expect(AppCounter.utcDay(clock.now) == "2026-12-03")
  }

  @Test func theDailyKeyIsNeverKept() throws {
    // held in memory only: another counter on the same day (a relaunch) makes its own,
    // and nothing about it is in the app's defaults
    let clock = Clock(Self.noon)
    let a = counter(clock: clock, sent: Sent())
    let b = counter(clock: clock, sent: Sent())
    a.count(.screen(.home))
    b.count(.screen(.home))
    let ka = try decode(a.flush()[0]).client_key
    let kb = try decode(b.flush()[0]).client_key
    #expect(ka != kb)
    let kept = UserDefaults.standard.dictionaryRepresentation().values.compactMap { $0 as? String }
    #expect(!kept.contains(ka) && !kept.contains(kb))
  }

  @Test func theDailyKeyIsNotTheMembersKey() throws {
    let defaults = UserDefaults(suiteName: "AppCountsTests.\(UUID().uuidString)")!
    let store = DeviceMemberIDStore(defaults: defaults)
    store.save("member-123")
    let c = counter(clock: Clock(Self.noon), sent: Sent())
    c.count(.screen(.home))
    let key = try decode(c.flush()[0]).client_key
    #expect(key != store.load())
    #expect(!key.contains("member"))
  }

  @Test func platformSpellings() {
    #expect(CountPlatform.allCases.map(\.rawValue) == ["iOS", "iPadOS", "tvOS", "visionOS", "macOS"])
    #expect(CountPlatform.iPhoneApp(pad: false, onMac: false) == .iOS)
    #expect(CountPlatform.iPhoneApp(pad: true, onMac: false) == .iPadOS)
    #expect(CountPlatform.iPhoneApp(pad: true, onMac: true) == .macOS)
    #expect(CountPlatform.iPhoneApp(pad: false, onMac: true) == .macOS)
    for p in CountPlatform.allCases {
      let c = AppCounter(
        enabled: true, platform: p, appVersion: "1.7.0", collector: URL(string: "https://collector.invalid/")!,
        now: { Self.noon }, send: { _ in })
      c.count(.screen(.home))
      #expect((try? decode(c.flush()[0]).platform) == p.rawValue)
    }
  }

  @Test func theGateKeepsDebugTestsAndTheSimulatorSilent() {
    let none: (String) -> Bool = { _ in false }
    // a Release build on a device, not under test: the only case that sends
    #expect(CountGate.allows(compiled: true, environment: [:], loaded: none))
    // compiled for Debug, the simulator or the Mac: never
    #expect(!CountGate.allows(compiled: false, environment: [:], loaded: none))
    // a test run or a simulator's process, whatever was compiled
    #expect(!CountGate.allows(compiled: true, environment: ["XCTestConfigurationFilePath": "/x"], loaded: none))
    #expect(!CountGate.allows(compiled: true, environment: ["XCTestSessionIdentifier": "x"], loaded: none))
    #expect(!CountGate.allows(compiled: true, environment: ["SIMULATOR_UDID": "x"], loaded: none))
    #expect(!CountGate.allows(compiled: true, environment: [:], loaded: { $0 == "XCTestCase" }))
    #expect(!CountGate.allows(compiled: true, environment: [:], loaded: { $0 == "XCUIApplication" }))
    // this test run: compiled off (Debug, or the Mac either way), and off as it runs
    #expect(CountGate.compiled == false)
    #expect(CountGate.here == false)
    #expect(AppCounter.shared.enabled == false)
  }

  @Test func aCounterThatIsOffSendsNothing() {
    let sent = Sent()
    let c = counter(enabled: false, clock: Clock(Self.noon), sent: sent)
    c.count(.screen(.home))
    #expect(c.pending.isEmpty)
    #expect(c.flush().isEmpty)
    #expect(sent.requests.isEmpty)
  }

  @Test func onlyTheListsNamesCanGo() throws {
    let names = Set(CountedScreen.allCases.map(\.rawValue)).union(CountedAction.allCases.map(\.rawValue))
    // every name is short, plain and unique: no room for anything else in it
    #expect(names.count == CountedScreen.allCases.count + CountedAction.allCases.count)
    for n in names {
      #expect(n.count <= 40)
      #expect(n.allSatisfy { $0.isASCII && ($0.isLowercase || $0.isNumber || "_/-".contains($0)) }, "\(n)")
    }
    // free-form text never maps to a name
    for text in ["minnesota", "K7MPQ2RSTWXY", "Mighty Maple", "", "Day", "kid", "1234"] {
      #expect(CountedAction.scene(text) == nil)
      #expect(CountedAction.opponent(text) == nil)
    }
    #expect(CountedAction.scene(nil) == nil)
    // one action for each of the engine's nine scenes
    let scenes = ["day", "beach", "night", "tournament", "court", "snow", "bw", "neon", "mars"]
    #expect(Set(scenes.compactMap(CountedAction.scene)).count == 9)
    #expect(["beginner", "club", "pro"].compactMap(CountedAction.opponent).count == 3)
    // whatever is counted, the body names only list members
    let c = counter(clock: Clock(Self.noon), sent: Sent())
    for s in CountedScreen.allCases { c.count(.screen(s)) }
    for a in CountedAction.allCases { c.count(.action(a)) }
    let body = try decode(c.flush()[0])
    #expect(body.events.allSatisfy { names.contains($0.name) && ["screen", "action"].contains($0.kind) })
  }

  @Test func theStubIsHandedEachRequest() async throws {
    let sent = Sent()
    let c = counter(clock: Clock(Self.noon), sent: sent)
    c.count(.screen(.home))
    c.flush()
    for _ in 0..<200 where sent.requests.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
    #expect(sent.requests.count == 1)
    #expect(sent.requests[0].url?.host == "collector.invalid")
  }

  @Test func theCollectorIsThrowingWoods() {
    #expect(AppCounter.collector.absoluteString == "https://tinylytics.app/collector/app/kBzN1rZU3w1qyYHdjiFm")
  }
}
