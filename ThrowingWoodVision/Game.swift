import CryptoKit
import Foundation
import SwiftUI
import KubbEngine
import KubbPitch
import KubbRenderer
import Observation
import QuartzCore
import simd

/// One game for the whole app: the engine's session, played at life size or on the table.
/// Every rule, throw and verdict is the session's; this only drives its clock, keeps the
/// last throw for a replay and freezes a moment for the inspector.
@MainActor @Observable final class Game {
  enum Kind: Equatable { case match, practice }
  enum Place: Equatable { case table, life }

  static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"

  private(set) var session: PitchSession?
  private(set) var kind: Kind?
  var place: Place = .table
  /// Bumped whenever something drawn may have changed.
  private(set) var revision = 0
  var message: String?

  /// The accessibility throw: look, pinch and hold to charge, let go. Off by default.
  var holdToThrow: Bool {
    didSet {
      UserDefaults.standard.set(holdToThrow, forKey: Self.holdKey)
      if holdToThrow, !oldValue { count(.throwByHoldingOn) }
    }
  }
  static let holdKey = "vision.holdToThrow"
  /// The scene chosen on Home, kept on the device: Play the computer, Practice and Inspect a
  /// set act on it.
  var scene: String {
    didSet { UserDefaults.standard.set(scene, forKey: Self.sceneKey) }
  }
  static let sceneKey = "vision.scene"
  /// The hand the wood waits by.
  var leftHanded: Bool {
    didSet { UserDefaults.standard.set(leftHanded, forKey: "vision.leftHanded") }
  }

  /// Throws this device has made: the first few get a line of coaching by the wood.
  private(set) var throwsMade = UserDefaults.standard.integer(forKey: "vision.throwsMade")

  /// Whether the life-size throw by hand can see the hands (the headset's `HandTracker`
  /// sets it).
  var hands = HandAccess.asking
  /// The throw by hand cannot be used now (hand tracking denied, missing, stopped or not
  /// seeing a hand) and Throw by holding is off: the coach line and the board say so on
  /// every throw, and the board offers Throw by holding. Only at life size, where the hand
  /// is tracked; the table takes the system's pinch and drag.
  var handsOff: Bool { place == .life && kind != nil && !holdToThrow && hands.swingOff }

  /// A few words by the wood: what went wrong with the last throw, why the hand cannot be
  /// seen, or for a new player how to throw. Empty when there is nothing to say.
  var coachLine: String {
    guard canThrow else { return "" }
    // the king between the stance and a field kubb (engine 1.13.0): first, with whatever
    // else the line says (a throw's hint, the hand not seen, how to throw) under it
    let rest = coachRest
    guard kingWarning else { return rest }
    return rest.isEmpty ? KingWords.inTheWay : KingWords.inTheWay + "\n" + rest
  }

  private var coachRest: String {
    if !hint.isEmpty { return hint }
    if handsOff, let line = hands.coachLine { return line }
    guard throwsMade < 3 else { return "" }
    if holdToThrow { return "Look at the target, pinch and hold, let go." }
    let wood = throwsKubb ? "kubb" : "baton"
    // the timed throw: pull for distance, let go to swing, pinch on the solid mark
    return place == .life ? "Pinch the \(wood), pull back, open your fingers, pinch on the solid mark."
      : "Pinch the \(wood), pull it toward you, let go, pinch on the solid mark."
  }

  /// The last throw played, kept whole.
  private(set) var lastTrack: SpatialTrack?
  var replay: Replay?
  var inspection: Inspection?
  /// Where the pieces were the moment the last throw began (the inspector's "before").
  private var wasPlaying = false
  private var handoffAge = 0.0
  /// When the charge held now began (the accessibility throw), on the system's clock: the
  /// same hold makes the same throw however the frames fall.
  private var chargeStart: TimeInterval?
  /// Seconds the charge has been held, while it is.
  var charge: Double? { chargeStart.map { ProcessInfo.processInfo.systemUptime - $0 } }
  var hint = ""
  /// Sounds and rings are the presentation's: it sets these.
  var onCue: ((PitchFeedback, SIMD3<Float>?) -> Void)?

  init() {
    let defaults = UserDefaults.standard
    #if DEBUG
    if let hold = ProcessInfo.processInfo.environment["VISION_HOLD_TO_THROW"] { defaults.set(hold == "1", forKey: Self.holdKey) }
    #endif
    holdToThrow = defaults.bool(forKey: Self.holdKey)
    scene = defaults.string(forKey: Self.sceneKey) ?? "day"
    leftHanded = defaults.bool(forKey: "vision.leftHanded")
    #if DEBUG
    // a UI test's kept match (VISION_TEST_KEPT: a snapshot's text), for Resume to open
    if let kept = ProcessInfo.processInfo.environment["VISION_TEST_KEPT"] { try? save.write(kept) }
    #endif
  }

  // MARK: Saving

  var save: MatchSave {
    var directory = URL.applicationSupportDirectory
    #if DEBUG
    if let value = ProcessInfo.processInfo.environment["VISION_TEST_SAVE"], let id = UUID(uuidString: value) {
      directory = URL.temporaryDirectory.appending(path: id.uuidString, directoryHint: .isDirectory)
    }
    #endif
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return MatchSave(file: directory.appending(path: "vision-match.json"))
  }

  /// A kept match that is not over (read at home).
  private(set) var canResume = false
  /// The kept match's scene name, for Resume.
  private(set) var resumeScene = ""
  /// The kept match last refused as too old, by its digest: it is said once, not every time
  /// Home appears (the file stays until a new match replaces it).
  private static let refusedKey = "vision.refusedSave"

  /// Look at the kept match without entering it.
  func checkSaved() {
    guard kind == nil else { return }
    var digest = "", kept = ""
    do {
      let s = try ensureSession()
      guard let text = try save.read(), !text.isEmpty else { canResume = false; return }
      kept = text
      digest = SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
      try s.restore(text, save: save)
      canResume = s.need != nil && s.need?.kind != "over"
      resumeScene = SceneID.entry(s.spatialLook).name
    } catch is OldMatch {
      // a match on an engine this build no longer carries: say so once, never just hide it
      canResume = false
      if UserDefaults.standard.string(forKey: Self.refusedKey) != digest {
        UserDefaults.standard.set(digest, forKey: Self.refusedKey)
        // in progress "can no longer be continued", finished "replayed"
        message = VersionWords.oldKept(kept)
        count(.oldDataRefused)
      }
    } catch { canResume = false }
  }

  /// The app left the foreground: a throw still being computed lands and is kept (its
  /// action is saved when it lands), and nothing held stays held.
  func background() {
    chargeStart = nil
    timed = nil
    replay?.playing = false
    if let s = session, kind != nil {
      do { try s.finishFlight() } catch { message = String(describing: error) }
    }
    bump()
  }

  private func ensureSession() throws -> PitchSession {
    if let session { return session }
    let s = try PitchSession(appVersion: Self.version)
    // the end camera, never the watch camera (the owner, 2026-12-04: "I think in there your
    // view is just where you are"; docs/VISIONOS.md)
    s.watchCamera = nil
    s.onFeedback = { [weak self] cue in self?.cue(cue) }
    session = s
    return s
  }

  // MARK: Starting

  /// The scenes the engine offers, its order.
  var scenes: [(id: String, name: String)] {
    (try? ensureSession())?.options.rows.first { $0.id == "scene" }?.choices.compactMap {
      $0.count >= 2 ? ($0[0], $0[1]) : nil
    } ?? SceneID.shownNames
  }

  /// The computer's levels from the engine's row, Kid first as the iPhone offers it.
  var levels: [(id: String, name: String)] {
    let row = (try? ensureSession())?.options.rows.first { $0.id == "computer" }?.choices.compactMap {
      $0.count >= 2 ? ($0[0], $0[1]) : nil
    } ?? []
    return row.filter { $0.0 == "kid" } + row.filter { $0.0 != "kid" }
  }

  /// The last match's scene and opponent, for Play again.
  private(set) var lastStart: (scene: String, level: String)?

  func startMatch(scene: String, level: String) {
    lastStart = (scene, level)
    perform { s in
      // the engine's own rules (the opening throw to the king, raising by hand, its wind):
      // the headset asks only where and whom, so nothing kept from another card applies
      var picks = s.options.choosing(scene: scene, s.options.defaults)
      picks["computer"] = level
      let name = PlayerName.load(.standard, names: s.names)
      try s.startSolo(name: name, selections: picks, throw: ThrowChoice.load(.standard), save: save)
      kind = .match
      resetPresentation()
      countedOpen = true
      if level == "kid" || s.need?.kid == true {
        AppCounter.shared.count(.action(.matchStartedKid))
      } else {
        count(.matchStartedSolo)
        count(.scene(scene))
        count(.opponent(level))
      }
    }
  }

  func resume() {
    perform { s in
      guard let text = try save.read() else { return }
      try s.restore(text, save: save)
      kind = .match
      resetPresentation()
      countedOpen = s.need?.kind != "over"
    }
  }

  func practice(scene: String) {
    perform { s in
      try s.practice(scene: scene, throw: ThrowChoice.load(.standard))
      kind = .practice
      resetPresentation()
      count(.practiceStarted)
      count(.scene(scene))
    }
  }

  func leave() {
    replay = nil
    inspection = nil
    chargeStart = nil
    timed = nil
    timedLast = nil
    if let s = session { try? s.finishFlight() }
    kind = nil
    bump()
  }

  private func resetPresentation() {
    cachedPieces = nil
    lastTrack = nil
    replay = nil
    inspection = nil
    chargeStart = nil
    timed = nil
    timedLast = nil
    hint = ""
    wasPlaying = false
    bump()
  }

  // MARK: The clock

  /// One display frame. The pitch stands still while it is inspected.
  func tick(_ dt: Double) {
    guard let s = session, kind != nil else { return }
    if inspection != nil { return }
    if let r = replay {
      if r.advance(dt, cue: { cue, at in onCue?(cue, at) }) { bump() }
      return
    }
    do {
      let moved = try s.tick(dt)
      if s.hasPlayback && !wasPlaying, let track = s.spatialTrack() { lastTrack = track }
      wasPlaying = s.hasPlayback
      if s.handoff != nil {
        handoffAge += dt
        if handoffAge > 1.6 { s.dismissHandoff(); handoffAge = 0; bump() }
      } else { handoffAge = 0 }
      if chargeStart != nil { bump() }
      stepTimed()
      if moved { bump() }
      if countedOpen, kind == .match, s.need?.kind == "over" {
        countedOpen = false
        AppCounter.shared.count(.action(s.need?.kid == true ? .matchFinishedKid : .matchFinishedSolo))
      }
    } catch { message = String(describing: error) }
  }

  func bump() {
    revision &+= 1
    let king = canThrow && session?.kingWarning == true
    if king != kingWarning {
      kingWarning = king
      // said once as it comes, not again while it stays
      if king { AccessibilityNotification.Announcement(KingWords.inTheWay).post() }
    }
  }

  /// "The king is in the way" shows by the wood (PitchSession.kingWarning, engine 1.13.0):
  /// the aim marker's line from the stance meets the king on its way to a field kubb.
  private(set) var kingWarning = false

  @ObservationIgnored private var cachedPieces: (revision: Int, pieces: [SpatialPiece])?
  /// The live pitch's pieces, read again only when the session changed.
  func pieces(of s: PitchSession) -> [SpatialPiece] {
    if !s.playing, !s.raiseShowing, let c = cachedPieces, c.revision == s.revision { return c.pieces }
    let p = s.spatialPieces
    cachedPieces = (s.revision, p)
    return p
  }

  private func cue(_ cue: PitchFeedback) {
    onCue?(cue, nil)
  }

  private func perform(_ body: (PitchSession) throws -> Void) {
    do {
      let s = try ensureSession()
      try body(s)
      bump()
    } catch is OldMatch {
      // only Resume opens a kept match here, and Home offers it only for one in progress
      message = VersionWords.oldSave
      count(.oldDataRefused)
    } catch { message = String(describing: error) }
  }

  // MARK: Throwing

  /// The person may throw now.
  var canThrow: Bool {
    guard let s = session, kind != nil, replay == nil, inspection == nil else { return false }
    return s.canAim
  }

  /// The wood waiting is a kubb (an inkast) rather than a baton.
  var throwsKubb: Bool { session?.need?.setup?.projectile == "kubb" }

  /// Throw by holding's throw: its delivery goes to the session as the iPhone's Direct
  /// throw did.
  @discardableResult func release(_ delivery: DirectStroke.Delivery) -> Bool {
    guard canThrow, let s = session, let id = s.beginMeterInput() else { return false }
    do {
      let thrown = try s.applyDirectStroke(delivery, contact: id)
      hint = thrown ? "" : "Hold a little longer before letting go."
      if thrown { madeOne() }
      bump()
      return thrown
    } catch {
      message = String(describing: error)
      return false
    }
  }

  private func madeOne() {
    throwsMade += 1
    UserDefaults.standard.set(throwsMade, forKey: "vision.throwsMade")
  }

  // MARK: The timed throw

  /// The one clock the timed throw is judged on: the system's, which a tracked hand's
  /// timestamps share. A gesture's time (a `Date`) is brought onto it by `uptime(of:)`.
  static var now: TimeInterval { CACurrentMediaTime() }
  static func uptime(of date: Date) -> TimeInterval { now - Date().timeIntervalSince(date) }

  /// The stroke being pulled or swung (TimedThrow.swift, the iPhone's and the web's): the
  /// pull is the hand's (`SpatialPull`), the swing and the release are the stroke's own.
  private(set) var timed: TimedThrow?
  /// The last release or let-down: its words stay 3 s, its arm 1.2 s (ThrowHud.tune).
  private(set) var timedLast: (words: String?, back: Double, stop: Double?, at: TimeInterval)?
  /// The swing is sweeping: the next pinch anywhere is the release.
  var swinging: Bool { timed?.phase == .swing }
  /// When the last release came: a tracked hand and the system may both see that pinch.
  @ObservationIgnored private var releasedAt: TimeInterval?
  /// A pinch now is the release (or the one just made, seen again by the system's gesture),
  /// never an aim.
  var releasing: Bool { swinging || releasedAt.map { Self.now - $0 < 0.4 } == true }
  /// The heads-up display is drawn moving: a pull, a swing, or the last words still up.
  var timedLive: Bool {
    timed != nil || timedLast.map { Self.now - $0.at < ThrowHud.tune.words } == true
  }

  /// The wood taken at `time`: the pull begins.
  @discardableResult func beginPull(_ pull: SpatialPull, at time: TimeInterval) -> Bool {
    guard canThrow, timed == nil else { return false }
    timed = pull.stroke(at: time)
    timedLast = nil
    hint = ""
    bump()
    return true
  }

  /// The hand's offset from where it took the wood, in the frame that faces the throw.
  func trackPull(_ pull: SpatialPull, _ offset: SIMD3<Float>) {
    guard var s = timed, s.phase == .pull else { return }
    pull.track(&s, offset)
    timed = s
  }

  /// The fingers opened at `time`: the swing starts, or a short pull is let down.
  func letGo(at time: TimeInterval) {
    guard var s = timed, s.phase == .pull else { return }
    if s.start(at: time) {
      timed = s
    } else {
      timed = nil
      timedLast = (TimedThrow.words(.pull, offMs: nil), s.back, nil, Self.now)
      if s.back > 2 { hint = "Pull back further, then open your fingers." }
    }
    bump()
  }

  /// A pinch while the swing sweeps, judged on its own `time`: on the swing it throws at
  /// the arm the sweep had reached; too early or too late lets the throw down. True when
  /// the pinch was the release (whatever came of it), so it does nothing else.
  @discardableResult func tap(at time: TimeInterval) -> Bool {
    guard let s = timed, s.phase == .swing else { return false }
    timed = nil
    releasedAt = Self.now
    let r = s.release(at: time)
    var off: Double?, stop: Double?
    if case .thrown(_, let at) = r {
      stop = at
      off = s.offMs(stop: at, releaseLo: session?.dial.releaseLo, releaseHi: session?.dial.releaseHi)
    }
    timedLast = (TimedThrow.words(r, offMs: off), s.back, stop, Self.now)
    switch r {
    case .early: hint = "Too early: wait for the solid mark."
    case .late: hint = "Too late: pinch sooner."
    case .pull: hint = ""
    case .thrown(let back, let at):
      guard canThrow, let session, let id = session.beginMeterInput() else { break }
      do {
        if try session.applyTimedThrow(back: back, stop: at, contact: id) {
          hint = ""
          madeOne()
        }
      } catch { message = String(describing: error) }
    }
    bump()
    return true
  }

  /// The wood dropped with nothing thrown (a pinch the system took away, the turn moved on).
  func cancelTimed() {
    guard timed != nil else { return }
    timed = nil
    bump()
  }

  /// Each frame: a swing past twelve o'clock with no pinch is let down, and a stroke the
  /// match no longer waits for is dropped.
  private func stepTimed() {
    guard let s = timed else {
      // the last words gone: the display stops drawing
      if let last = timedLast, Self.now - last.at >= ThrowHud.tune.words {
        timedLast = nil
        bump()
      }
      return
    }
    if !canThrow {
      timed = nil
      bump()
    } else if s.late(at: Self.now) {
      timed = nil
      timedLast = (TimedThrow.words(.late, offMs: nil), s.back, nil, Self.now)
      hint = "Too late: pinch sooner."
      bump()
    }
  }

  /// What the heads-up display draws now: the dial from the stroke while one is live, the
  /// release's arm held a moment after it and fading, and the words (the iPhone's
  /// timedDial and hudShown). Nil when nothing is shown.
  func hud(at now: TimeInterval) -> (dial: DialState, words: [String], alpha: Double)? {
    guard let s = session, kind != nil, replay == nil, inspection == nil else { return nil }
    let dial = s.dial
    let distance = MeterWords.distance(s.distance)
    if let stroke = timed {
      let d = dial.timed(stroke, arm: stroke.arm(at: now))
      return (d, [Self.spatialWords(d.prompt), distance].compactMap { $0 }, 1)
    }
    guard let last = timedLast else { return nil }
    let since = now - last.at
    let alpha = last.stop == nil ? (since < ThrowHud.tune.words ? 1 : 0) : Double(ThrowHud.fade(since: since))
    guard alpha > 0 else { return nil }
    var shown = dial
    if let stop = last.stop, since < ThrowHud.tune.hold {
      shown = dial.drawn(phase: "swinging", arm: stop, back: last.back, prompt: nil)
    }
    let words = since < ThrowHud.tune.words ? Self.spatialWords(last.words) : nil
    return (shown, [words, distance].compactMap { $0 }, alpha)
  }

  /// The phone's words for a hand in space: the pull is back, not down, and the tap a pinch.
  static func spatialWords(_ words: String?) -> String? {
    switch words {
    case "PULL DOWN ↓": "PULL BACK"
    case "EASE OFF ↑": "EASE OFF"
    case "TAP ON THE SOLID MARK!": "PINCH ON THE SOLID MARK!"
    case "TOO LATE: TAP SOONER": "TOO LATE: PINCH SOONER"
    default: words
    }
  }

  func aim(at point: SIMD3<Float>, stance: Bool = false) {
    guard let s = session, inspection == nil, replay == nil else { return }
    do {
      try s.aimSpatially(point, stance: stance)
      bump()
    } catch { message = String(describing: error) }
  }

  // The accessibility throw.
  func beginCharge() {
    guard canThrow else { return }
    chargeStart = ProcessInfo.processInfo.systemUptime
    bump()
  }

  func endCharge() {
    guard let held = charge else { return }
    chargeStart = nil
    if let d = SpatialCharge.delivery(draw: SpatialCharge.draw(after: held)) {
      release(d)
    } else {
      hint = "Hold a little longer before letting go."
      bump()
    }
  }

  /// The accessibility throw for VoiceOver (whose activate is a tap, which cannot hold): a
  /// throw at the planned strength, the draw the ring's mark shows, as a hold let go on the
  /// mark makes it (`SpatialCharge.planned`).
  @discardableResult func throwAtPlannedStrength() -> Bool {
    guard canThrow, let s = session else { return false }
    chargeStart = nil
    guard let d = SpatialCharge.planned(s) else { return false }
    return release(d)
  }

  func cancelCharge() {
    chargeStart = nil
    bump()
  }

  var chargeDraw: Double? { charge.map(SpatialCharge.draw(after:)) }

  // MARK: Raising, punishment, the computer

  /// Nothing acts on the match while a replay or an inspected moment is showing.
  private var live: Bool { replay == nil && inspection == nil }

  func raise(end index: Int) {
    guard live else { return }
    perform { s in _ = try s.raiseTap(index) }
  }

  func pickLying(_ id: String) {
    guard live else { return }
    perform { s in try s.pickLying(id: id) }
  }

  func placePunishment() {
    guard live else { return }
    perform { s in try s.placePunishment() }
  }

  func skipComputer() {
    perform { s in
      if s.raiseShowing { try s.skipRaise() }
      try s.skipComputer()
    }
  }

  func resign() {
    perform { s in try s.resign() }
  }

  func sheet() -> ScoreSheet? { try? session?.sheet() }

  // MARK: Replay

  func startReplay() {
    guard let track = lastTrack else { return }
    inspection = nil
    replay = Replay(track: track)
    count(.replayOpened)
    bump()
  }

  func endReplay() {
    replay = nil
    bump()
  }

  // MARK: Inspecting a position

  func inspect() {
    let pieces = replay?.pieces ?? session.map { self.pieces(of: $0) } ?? []
    // a live throw frozen mid-flight is held at its own moment, as a replay is
    let live = session?.hasPlayback == true ? session?.spatialPlaybackTime : nil
    inspection = Inspection(pieces: pieces, track: replay?.track ?? lastTrack, at: replay?.time ?? live)
    replay?.playing = false
    count(.visionPositionInspector)
    bump()
  }

  // MARK: Counts (docs/ANALYTICS.md)

  /// A match started and not yet counted finished (in memory only).
  @ObservationIgnored private var countedOpen = false
  /// A Kid match is the one being played: nothing from inside it is counted but its start
  /// and finish.
  private var inKidMatch: Bool { kind == .match && session?.need?.kid == true }
  /// One screen from the fixed list, unless inside a Kid match.
  func count(_ screen: CountedScreen) {
    guard !inKidMatch else { return }
    AppCounter.shared.count(.screen(screen))
  }
  /// One action from the fixed list, unless inside a Kid match.
  private func count(_ action: CountedAction?) {
    guard let action, !inKidMatch else { return }
    AppCounter.shared.count(.action(action))
  }

  func endInspection() {
    inspection = nil
    bump()
  }

  // MARK: What the board says

  var board: Board {
    guard let s = session, let kind else { return Board() }
    var b = Board()
    b.scene = SceneID.entry(s.spatialLook).name
    if kind == .practice {
      b.title = "Practice"
      b.line = s.result?.headline ?? (throwsKubb ? "Throw the kubb" : "Throw at a kubb")
      return b
    }
    let n = s.need
    if n?.kid == true { b.scene += " · Kid match" }
    let teams = n?.teams ?? [:]
    b.teamA = teams["A"] ?? "You"
    b.teamB = teams["B"] ?? "Computer"
    b.baseA = n?.standing?["A"]
    b.baseB = n?.standing?["B"]
    if let r = replay {
      b.title = "Replay"
      b.line = r.track.headline ?? ""
      return b
    }
    if let w = n?.winner {
      b.title = "\(w.winnerName) wins"
      b.line = "Turn \(w.turns)"
      b.over = true
      return b
    }
    if let turn = n?.turn {
      // the iPhone's header words: "Turn 4 · baton 2 of 6 · 2 field kubbs"
      let setup = n?.setup
      b.title = HeaderWords.line(turn: turn, n: setup?.n, of: setup?.of, projectile: setup?.projectile,
                                 watching: false, at: s.railAt, thrower: setup?.thrower)
    }
    if let a = b.baseA, let bb = b.baseB {
      b.countsLabel = HeaderWords.counts(a: a, b: bb, teamA: b.teamA, teamB: b.teamB)
    }
    b.computer = s.computerTurn || n?.cpu == true
    if let result = s.result?.headline {
      b.line = result
    } else if let h = s.handoff {
      b.line = HandoffWords.title(h, own: h.to == "A")
    } else {
      switch n?.kind {
      case "togo": b.line = s.togoToThrow ? "Your throw to go: at the king" : "Waiting for the computer"
      case "raise": b.line = n?.cpu == true ? "The computer raises" : "Raise the kubb: pick an end"
      case "punish": b.line = n?.cpu == true ? "The computer places a kubb" : "Place the punishment kubb"
      case "throw":
        if n?.cpu == true { b.line = "The computer throws" }
        else if n?.setup?.kingShot == true { b.line = "The king shot" }
        else { b.line = throwsKubb ? "Throw the kubb into their half" : "Your throw" }
      default: b.line = ""
      }
    }
    return b
  }
}

struct Board: Equatable {
  var scene = ""
  var title = ""
  var line = ""
  var teamA = ""
  var teamB = ""
  var baseA: Int?
  var baseB: Int?
  var computer = false
  var over = false
  var countsLabel = ""
}

/// The last throw on its own clock: full speed or slow, paused or playing.
@MainActor @Observable final class Replay {
  enum Viewpoint: String, CaseIterable { case line = "From the line", target = "By the targets" }
  let track: SpatialTrack
  var time = 0.0
  var slow = true
  var playing = true
  var viewpoint: Viewpoint = .line
  private var nextCue = 0

  init(track: SpatialTrack) { self.track = track }

  var pieces: [SpatialPiece] { track.pieces(at: time) }

  func advance(_ dt: Double, cue: (PitchFeedback, SIMD3<Float>?) -> Void) -> Bool {
    guard playing else { return false }
    time = min(track.duration, time + dt * (slow ? 0.25 : 1))
    while nextCue < track.cues.count, track.cues[nextCue].time <= time {
      cue(track.cues[nextCue].cue, nil)
      nextCue += 1
    }
    if time >= track.duration { playing = false }
    return true
  }

  func restart() {
    time = 0
    nextCue = 0
    playing = true
  }

  /// The thrown piece's first and last points: where it was thrown from and where it went.
  var ends: (from: SIMD3<Float>, to: SIMD3<Float>)? {
    let p = track.path(step: 0.05)
    guard let a = p.first, let b = p.last else { return nil }
    return (a, b)
  }
}

/// A moment held still for looking at: its pieces, the throw it came from, and what to show.
@MainActor @Observable final class Inspection {
  let pieces: [SpatialPiece]
  let track: SpatialTrack?
  let at: Double?
  var shapes = true
  var contacts = false
  var path = true
  var selected: String?

  init(pieces: [SpatialPiece], track: SpatialTrack?, at: Double?) {
    self.pieces = pieces
    self.track = track
    self.at = at
  }
}
