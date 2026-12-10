import Foundation
import KubbEngine
import Testing

@testable import KubbPitch
@testable import KubbRenderer

// The PIN on a phone (2.1.2, the Pin board; the web's src/ui/pin.js and its
// finding-client test): the host's row, the arriving gate and what each member is shown,
// on the in-process pitch server (Pitch/FakePitch.swift).

@MainActor private final class PinID: MemberIDStore {
  var id: String?
  init(_ id: String) { self.id = id }
  func load() -> String? { id }
  func save(_ id: String) { self.id = id }
}

@MainActor private func soon(_ test: () -> Bool) async throws {
  for _ in 0..<3000 {
    if test() { return }
    try await Task.sleep(for: .milliseconds(2))
  }
  throw PitchError("test-timeout")
}

private func quick() -> PitchClient.Timing {
  var t = PitchClient.Timing()
  t.firstRetry = .milliseconds(2)
  t.retry = .milliseconds(2)
  t.retryMax = .milliseconds(5)
  t.answer = .seconds(600)
  t.ping = .seconds(600)
  return t
}

/// A 2.1 phone: revision 3 (a guest's, no card).
@MainActor private func phone(_ fake: FakePitch, _ id: String, name: String, create: Bool, observe: Bool = false)
  throws -> OnlinePitch
{
  try OnlinePitch(
    url: URL(string: "ws://127.0.0.1:1")!, link: try #require(PitchLink(fake.code)).observing(observe), create: create,
    name: name, appVersion: "0.0-test", store: PinID(id), observerStore: PinID(id), timing: quick(),
    defaults: UserDefaults(suiteName: "pin-\(UUID().uuidString)")!, factory: fake.factory,
    cards: PitchCards(current: { nil }, renew: { nil }))
}

@MainActor private func type(_ gate: PinGate, _ digits: String) {
  for c in digits { gate.press(.digit(Int(String(c))!)) }
}

@Suite @MainActor struct PinGateTests {
  /// The web's finding-client test, on two phones: the host sets 4071, someone new is
  /// asked naming the host, 1111 is wrong with the digits kept, 4071 joins, the joiner is
  /// told without the digits, and CLEAR clears it for both.
  @Test func theHostSetsOneAndSomeoneNewIsAsked() async throws {
    let fake = FakePitch(code: "k7mpq2rstwxy")
    let host = try phone(fake, "Member_Host1", name: "Mighty Maple", create: true)
    defer { host.close() }
    host.connect()
    try await soon { host.stage == .lobby && host.isHost }
    // the host's row: empty, the "leave it empty" note
    #expect(host.pinRowNote == PinWords.rowNoteOff && host.shownPinDigits == nil)
    #expect(host.setPin("4071"))
    try await soon { host.pinOn }
    #expect(host.shownPinDigits == "4071" && host.pinRowNote == PinWords.rowNoteOn)

    let guest = try phone(fake, "Member_Guest1", name: "Bold Birch", create: false)
    defer { guest.close() }
    guest.connect()
    try await soon { guest.pinGate != nil }
    let gate = try #require(guest.pinGate)
    #expect(gate.kicker == "YOU'RE INVITED · PARK")
    // the pitch's name as its lobby shows it (spun from the scene's words), from the refusal
    #expect(host.pitchName != nil && gate.title == host.pitchName)
    #expect(gate.has == "Mighty Maple's pitch has a PIN. Ask them for it.")
    #expect(!gate.canJoin() && gate.said == nil)
    #expect(guest.stage == .connecting && fake.members[guest.pitch.you] == nil)
    // 1111: wrong, the digits kept
    type(gate, "11")
    #expect(gate.spokenValue == "2 numbers typed" && !gate.canJoin())
    type(gate, "119")  // at most four
    #expect(gate.digits == "1111" && gate.canJoin())
    gate.join()
    #expect(!gate.canJoin(), "JOIN off while the pitch answers")
    try await soon { gate.said != nil }
    #expect(gate.said == "That's not the PIN. Check with Mighty Maple." && gate.digits == "1111")
    #expect(guest.pinGate === gate, "the same card")
    // 4071: in, and the gate goes
    for _ in 0..<4 { gate.press(.delete) }
    gate.press(.delete)
    #expect(gate.digits.isEmpty && gate.spokenValue == "Empty")
    type(gate, "4071")
    gate.join()
    try await soon { guest.stage == .lobby }
    #expect(guest.pinGate == nil && guest.pinOn)
    // the joiner is told, never shown the digits
    #expect(guest.pinRowNote == PinWords.rowHas && guest.shownPinDigits == nil)
    #expect(!guest.setPin("1234"), "not the host's")

    // CLEAR: the pitch has none, for both
    #expect(host.setPin(nil))
    try await soon { !host.pinOn && !guest.pinOn }
    #expect(host.pinRowNote == PinWords.rowNoteOff && guest.pinRowNote == nil)
  }

  /// A key pressed while the pitch answers never turns JOIN back on (Codex on #229).
  @Test func joinStaysOffUntilTheAnswer() {
    let gate = PinGate(PinAsk(why: .needed, name: nil, scene: "snow", host: nil))
    var sent: [String] = []
    gate.onJoin = { sent.append($0) }
    for d in [1, 1, 1, 1] { gate.press(.digit(d)) }
    gate.join()
    gate.press(.digit(2))
    gate.press(.delete)
    for d in [1] { gate.press(.digit(d)) }
    #expect(!gate.canJoin())
    gate.join()
    #expect(sent == ["1111"])
    gate.ask(PinAsk(why: .wrong))
    #expect(gate.canJoin())
  }

  /// The refusal's names are someone else's words: a name the engine does not take is
  /// never shown on the gate, which says "the host" instead (Codex on #229).
  @Test func aNameTheEngineDoesNotTakeIsNotShown() async throws {
    let fake = FakePitch(code: "k7mpq2rstwxz")
    let host = try phone(fake, "Member_Host2", name: "Mighty Maple", create: true)
    defer { host.close() }
    host.connect()
    try await soon { host.stage == .lobby && host.isHost }
    #expect(host.setPin("4071"))
    try await soon { host.pinOn }
    // as a build that sent any name would leave it on the pitch
    let id = host.pitch.you
    let me = (fake.members[id]?.me ?? []).map { $0.0 == "name" ? ("name", JS.string("visit example dot com")) : $0 }
    fake.members[id]?.me = me
    let guest = try phone(fake, "Member_Guest2", name: "Bold Birch", create: false)
    defer { guest.close() }
    guest.connect()
    try await soon { guest.pinGate != nil }
    let gate = try #require(guest.pinGate)
    #expect(gate.has == "This pitch has a PIN. Ask the host.")
    #expect(PinWords.wrong(gate.host) == "That's not the PIN. Check with the host.")
  }

  /// The host's digits go when another member sets a new PIN, and after a reconnect (a
  /// PIN set meanwhile would not be known here); the row then says the pitch has one.
  @Test func theHostsDigitsAreForgottenWhenNotKnownToBeThePitchs() async throws {
    let fake = FakePitch(code: "k7mpq2rstwxz")
    let host = try phone(fake, "Member_Host1", name: "Mighty Maple", create: true)
    defer { host.close() }
    host.connect()
    try await soon { host.stage == .lobby && host.isHost }
    #expect(host.setPin("4071"))
    try await soon { host.shownPinDigits == "4071" }
    // another member (a host after this one) set a new PIN
    fake.live.first?.push(#"{"t":"pin","pin":true,"by":"Someone_Else1","ts":1}"#)
    try await soon { host.shownPinDigits == nil }
    #expect(host.pinOn && host.pinRowNote == PinWords.rowHasHost)
    // set again here, then back after a drop
    #expect(host.setPin("5555"))
    try await soon { host.shownPinDigits == "5555" }
    fake.dropAll()
    try await soon { fake.live.count == 1 && host.stage == .lobby && host.pitch.status == .open }
    #expect(host.shownPinDigits == nil && host.pinOn && host.pinRowNote == PinWords.rowHasHost)
  }

  /// A member already on the pitch is never asked; a watcher is asked as a player is.
  @Test func aMemberAlreadyOnIsNeverAskedAndWatchingAsksToo() async throws {
    let fake = FakePitch(code: "k7mpq2rstwx2")
    let host = try phone(fake, "Member_Host1", name: "Mighty Maple", create: true)
    defer { host.close() }
    host.connect()
    try await soon { host.stage == .lobby && host.isHost }
    let guest = try phone(fake, "Member_Guest1", name: "Bold Birch", create: false)
    defer { guest.close() }
    guest.connect()
    try await soon { guest.stage == .lobby }
    #expect(host.setPin("4071"))
    try await soon { guest.pinOn }
    let you = guest.pitch.you
    fake.links(of: you).last?.drop()
    try await soon { fake.links(of: you).count == 2 && guest.pitch.isJoined }
    #expect(guest.pinGate == nil)

    let watcher = try phone(fake, "Watcher_One1", name: "Gentle Ginkgo", create: false, observe: true)
    defer { watcher.close() }
    watcher.connect()
    try await soon { watcher.pinGate != nil }
    let gate = try #require(watcher.pinGate)
    type(gate, "4071")
    gate.join()
    try await soon { watcher.pinGate == nil && watcher.pitch.isJoined }
    #expect(watcher.observing && watcher.pinRowNote == nil)
  }

  /// A join refused for good after the PIN (full): its card, not the gate.
  @Test func aLaterRefusalClosesTheGate() async throws {
    let fake = FakePitch(code: "k7mpq2rstwx3")
    fake.pin = "4071"
    fake.fresh = false
    let guest = try phone(fake, "Member_Guest1", name: "Bold Birch", create: false)
    defer { guest.close() }
    guest.connect()
    try await soon { guest.pinGate != nil }
    #expect(guest.pinGate?.kicker == "YOU'RE INVITED · PARK" && guest.pinGate?.has == PinWords.has(nil))
    fake.live.first?.push(#"{"t":"error","code":"full","message":"full","re":"join"}"#)
    try await soon { guest.stage == .full }
    #expect(guest.pinGate == nil)
  }

  /// The gate's own rules: the scene's name in the kicker, the pitch's name, wait keeps
  /// JOIN off until the retry passes, and a digit after a wrong answer brings JOIN back.
  @Test func theGateWaitsAndKeepsItsDigits() async throws {
    let now = Date()
    let gate = PinGate(PinAsk(why: .needed, name: "Frosty Lantern", scene: "snow", host: "Brave Birch"), now: now)
    #expect(gate.kicker == "YOU'RE INVITED · SNOW" && gate.title == "Frosty Lantern")
    #expect(PinGate(PinAsk(why: .needed, scene: "nowhere")).kicker == "YOU'RE INVITED · PARK")
    var sent: [String] = []
    gate.onJoin = { sent.append($0) }
    type(gate, "4872")
    gate.join(now: now)
    gate.join(now: now)
    #expect(sent == ["4872"], "once while the pitch answers")
    gate.ask(PinAsk(why: .wait, retry: 120_000), now: now)
    #expect(gate.said == "Too many tries. Try again in 2 minutes." && gate.digits == "4872")
    #expect(!gate.canJoin(now: now.addingTimeInterval(119)))
    #expect(gate.canJoin(now: now.addingTimeInterval(121)))
    let short = PinGate(PinAsk(why: .wait, retry: 30), now: Date())
    type(short, "1234")
    #expect(short.said == "Too many tries. Try again in 1 minute.")
    try await soon { short.waitUntil == nil }
    #expect(short.canJoin())
  }
}
