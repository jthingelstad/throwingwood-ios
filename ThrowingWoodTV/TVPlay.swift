import GameController
import KubbPitch
import KubbRenderer
import Observation
import SwiftUI

// Playing on the TV itself (docs/TVOS.md "Playing on the TV"; the owner, 2026-12-03: "I
// still want to multiplayer pitch mode (kiosk) but we can also play on Apple TV"): practice
// and a match against the computer on the TV's own engine, through the same `PitchSession`
// a solo match on the iPhone and the headset plays on, thrown with the timed throw
// (TimedThrow.swift) from the Siri Remote or a game controller (CouchThrow.swift).
//
// - Siri Remote: swipe down on the clickpad to pull, lift to start the swing, click to
//   release. Before the throw the set-up list (AIM, ARC, TILT or SPIN, STAND) is worked
//   with the ring: up and down choose a row, left and right change it, Play/Pause goes to
//   the next row. A click moves on wherever nothing is being thrown.
// - A game controller: the right trigger's depth is the pull, letting go starts the swing,
//   A releases; the d-pad works the set-up list as the ring does, the shoulders step
//   through its rows.
//
// Every release is judged at its own time less this TV's lag (`TVLatency`), measured with
// the remote before the first throw on the TV and again from the start menu.

/// The TV's lag, measured by the latency check and kept on this Apple TV only.
@MainActor enum TVLatency {
  static let key = "tv.latency"
  /// The correction in seconds, nil before the TV has been measured.
  static var stored: Double? {
    get { UserDefaults.standard.object(forKey: key) as? Double }
    set {
      if let newValue { UserDefaults.standard.set(newValue, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
    }
  }
}

@MainActor enum TVPlayWords {
  static let practice = "PRACTICE"
  static let playComputer = "PLAY THE COMPUTER"
  static let kidMode = "KID MODE"
  static let computer = "COMPUTER"
  static let calibrate = "CHECK THE REMOTE"
  static func lagNow(_ s: Double) -> String { "This TV: \(ms(s)) lag." }
  static let lagNever = "Not checked yet. It runs before the first throw."
  static let startLine = "Or play here: throw with the Siri Remote or a game controller."

  static let checkTitle = "Check the remote"
  static let checkIntro =
    "TVs show the picture a little late. Click when the knob crosses the solid mark, eight times, and the game will take this TV's lag off every throw."
  static let checkStart = "Click to begin."
  static func checkPass(_ n: Int, of: Int) -> String { "\(n) of \(of)" }
  static let checkClick = "CLICK ON THE SOLID MARK"
  static func checkDone(_ s: Double) -> String { "This TV's lag: \(ms(s))." }
  static let checkWide =
    "Your clicks were uneven: the TV may be smoothing its picture. Turning on its game mode (in the TV's picture settings) helps."
  static let checkFailed = "Not enough clicks landed near the mark. Click to try again."
  static let checkAgain = "Click to play. Menu to check again."
  static let checkAgainBack = "Click to finish. Menu to check again."

  static let menuAgain = "Press Menu again to leave."
  static let swipe = "Swipe down on the clickpad to pull back."
  static let squeeze = "Squeeze the right trigger to pull back."
  static let aimHelp = "Swipe down to throw"
  static let setupHelp = "Up and down: choose · Left and right: change"
  static let aim = "AIM"
  static let stand = "STAND"
  static let aimKubb = "next kubb"
  static let aimRing = "the ring"
  static let aimKing = "the king"
  static let selectSkip = "Click to skip ahead"
  static let selectAgain = "Click to play again · Menu for the start"

  static func ms(_ s: Double) -> String { "\(Int((s * 1000).rounded())) ms" }

  /// The phone's words for the remote or the controller: the pull is a swipe or a squeeze,
  /// the tap a click or A.
  static func words(_ words: String?, trigger: Bool) -> String? {
    switch words {
    case "PULL DOWN ↓": trigger ? "SQUEEZE ↓" : "SWIPE DOWN ↓"
    case "LET GO TO SWING!": trigger ? "LET GO TO SWING!" : "LIFT TO SWING!"
    case "TAP ON THE SOLID MARK!": trigger ? "PRESS A ON THE SOLID MARK!" : "CLICK ON THE SOLID MARK!"
    case "TOO LATE: TAP SOONER": trigger ? "TOO LATE: PRESS SOONER" : "TOO LATE: CLICK SOONER"
    case ThrowHud.summonWords: trigger ? "SQUEEZE TO THROW" : "SWIPE DOWN TO THROW"
    default: words
    }
  }
}

/// A press the play screen reads: the clickpad's centre (or A), its ring's edges (or the
/// d-pad), Play/Pause (or a shoulder: `.next` and `.previous`).
enum TVPress { case select, left, right, up, down, next, previous }

/// The throw's set-up, a row each on the TV's list: the ring's up and down choose a row,
/// left and right change it (docs/TVOS.md "Playing on the TV").
enum TVSetting: CaseIterable, Equatable {
  case aim, arc, side, stand
}

/// Where a clickpad touch came from: UIKit's touches on the window, or the remote read
/// through GameController (`PadTouch`). Either may start a pull; the other is ignored until
/// it ends, so a remote both report is one pull, not two.
enum TVTouchSource { case window, pad }

/// Who reported a press: one click can come from two of them (the remote itself through
/// GameController, UIKit's press on the window, SwiftUI's command on the focused picture),
/// and only a second report from another source is the same click.
enum TVPressSource { case controller, window, command }

/// The TV's own match or practice, and the latency check.
@MainActor @Observable final class TVPlay {
  enum Kind: Equatable {
    case practice(scene: String)
    case match(scene: String, level: String)
    /// KID MODE (engine 2.1, its own offline game): the Kid computer and the Kid rules.
    case kid(scene: String)

    /// A match against the computer, Kid or not (practice is not one).
    var isMatch: Bool {
      if case .practice = self { return false }
      return true
    }
  }
  enum Check: Equatable {
    case intro
    case running(LatencyCheck)
    case done(LatencyCheck.Result)
    case failed
  }

  /// What is played: nil while only the latency check runs (from the start menu).
  let kind: Kind?
  private(set) var session: PitchSession?
  /// The latency check on screen; nil while playing.
  private(set) var check: Check?
  /// Bumped when what the overlay shows changes.
  private(set) var revision = 0
  /// The last line under the score (a stroke's hint, the remote's help).
  private(set) var hint = ""
  /// The stroke being pulled or swung.
  private(set) var timed: TimedThrow?
  /// The last release or let-down: its words stay 3 s, its arm 1.2 s (ThrowHud.tune).
  private(set) var timedLast: (words: String?, back: Double, stop: Double?, at: TimeInterval)?
  /// The last pull was the trigger's (the words say squeeze, not swipe).
  private(set) var trigger = false
  /// Menu was pressed once in a match: a second press within 3 s leaves.
  private(set) var leaveAsked: TimeInterval?
  /// Something went wrong with the engine: said on the screen.
  private(set) var message: String?
  /// The set-up row the ring's left and right change.
  private(set) var setting: TVSetting = .aim
  /// Each set-up row's name and value as last shown (`bump` keeps them).
  private(set) var setupRows: [(name: String, value: String)] = []

  @ObservationIgnored private var remote = RemotePull()
  /// The same clickpad through GameController (`PadTouch`), its own pull.
  @ObservationIgnored private var padPull = RemotePull()
  @ObservationIgnored private var pad = PadTouch()
  /// The source whose pull is the stroke now.
  @ObservationIgnored private var strokeFrom: TVTouchSource?
  /// The last press used: UIKit's press and the remote's own (GameController) report the
  /// same click, so a second report this close is dropped, whatever it says it was.
  @ObservationIgnored private var lastPress: (at: TimeInterval, kind: TVPress, from: TVPressSource)?
  @ObservationIgnored private var triggerPull = TriggerPull()
  @ObservationIgnored private var size = CGSize(width: 1920, height: 1080)
  /// The header's words as last shown (`frame` bumps `revision` when they change).
  @ObservationIgnored private var overlayShown = ""
  @ObservationIgnored private var countedOpen = false
  @ObservationIgnored private var controllers: [GCController] = []
  @ObservationIgnored private var connectObserver: NSObjectProtocol?
  @ObservationIgnored private let onLeave: () -> Void

  /// `kind` nil: the latency check alone, then `onLeave`.
  init(kind: Kind?, session: PitchSession?, onLeave: @escaping () -> Void) {
    self.kind = kind
    self.session = session
    self.onLeave = onLeave
    if kind == nil || TVLatency.stored == nil { check = .intro }
    watchControllers()
  }

  static func now() -> TimeInterval { DisplayModel.now() }
  /// Two reports of a click this close together are the same click, s.
  static let sameClick = 0.12

  /// The TV's title-safe margins, pt (the pitch display's wide view keeps the same).
  static let safe = ScreenInsets(top: 60, left: 80, bottom: 60, right: 80)

  // MARK: - Starting

  /// Sets out the pitch: a practice in `scene`, or a match against the computer.
  func begin(name: String) {
    guard let s = session, let kind else { return }
    do {
      switch kind {
      case .practice(let scene):
        try s.practice(scene: scene)
        AppCounter.shared.count(.action(.practiceStarted))
      case .match, .kid:
        try startMatch(s, name: name)
      }
    } catch { message = String(describing: error) }
    clearStroke()
    bump()
  }

  /// A match on the TV's pitch: against the computer at its level, or KID MODE's Kid match
  /// through the engine's own door (`startSolo(kid:)`: the Kid computer and rules, no
  /// throw to go), raising automatic as the couch match's.
  private func startMatch(_ s: PitchSession, name: String) throws {
    switch kind {
    case .match(let scene, let level):
      try s.startCouchSolo(name: name, scene: scene, level: level, throw: nil)
      AppCounter.shared.count(.action(.matchStartedSolo))
    case .kid(let scene):
      var picks = s.options.choosing(scene: scene, s.options.defaults)
      picks["raising"] = "auto"
      try s.startSolo(name: name, selections: picks, throw: nil, save: nil, kid: true)
      AppCounter.shared.count(.action(.matchStartedKid))
    case .practice, nil:
      return
    }
    countedOpen = true
  }

  /// Off the TV's pitch: a throw in the air lands, the controllers are let go.
  func end() {
    if let s = session { try? s.finishFlight() }
    timed = nil
    for c in controllers {
      c.extendedGamepad?.rightTrigger.valueChangedHandler = nil
      c.extendedGamepad?.rightShoulder.pressedChangedHandler = nil
      c.extendedGamepad?.leftShoulder.pressedChangedHandler = nil
      c.microGamepad?.buttonX.pressedChangedHandler = nil
      c.microGamepad?.dpad.valueChangedHandler = nil
      c.microGamepad?.reportsAbsoluteDpadValues = false
      c.microGamepad?.buttonA.pressedChangedHandler = nil
    }
    controllers = []
    if let connectObserver { NotificationCenter.default.removeObserver(connectObserver) }
    connectObserver = nil
    pad.cancel()
  }

  /// The Apple TV slept: nothing stays held, a throw in the air lands.
  func background() {
    if let s = session { try? s.finishFlight() }
    clearStroke()
    if case .running = check { check = .intro }
    bump()
  }

  /// Something changed that the board shows (a target stepped, the arc, a card put away):
  /// the next frame draws even when the session itself did not move.
  @ObservationIgnored private var boardChanged = false

  private func bump() {
    revision &+= 1
    boardChanged = true
    let rows = TVSetting.allCases.map { row($0) }
    if rows.map({ $0.name + $0.value }) != setupRows.map({ $0.name + $0.value }) { setupRows = rows }
  }

  // MARK: - The remote and the controller

  /// The clickpad's touch: a swipe down is the pull, the lift starts the swing. The window's
  /// touches and the pad's (GameController) each keep their own pull; the first to begin a
  /// stroke owns it until it lifts.
  func touch(_ phase: UITouch.Phase, y: Double, at t: TimeInterval, from source: TVTouchSource = .window) {
    guard check == nil, canThrow else {
      if phase == .ended || phase == .cancelled { cancelPull(source) }
      return
    }
    if let owner = strokeFrom, owner != source {
      if phase == .ended || phase == .cancelled { cancelPull(source) }
      return
    }
    switch phase {
    case .began:
      guard timed == nil else { return }
      withPull(source) { $0.began(y: y, at: t) }
    case .moved:
      guard timed == nil || timed?.phase == .pull, !triggerPull.held else { return }
      let began = withPull(source) { $0.moved(y: y, at: t) }
      if began {
        trigger = false
        timedLast = nil
        hint = ""
        strokeFrom = source
      }
      if let s = withPull(source, { $0.stroke }) {
        timed = s
        bump()
      }
    case .ended, .cancelled:
      let lifted = withPull(source) { $0.lifted() }
      guard let s = lifted else { return }
      timed = s
      letGo(at: t)
    default: break
    }
  }

  @discardableResult private func withPull<T>(_ source: TVTouchSource, _ body: (inout RemotePull) -> T) -> T {
    switch source {
    case .window: body(&remote)
    case .pad: body(&padPull)
    }
  }

  private func cancelPull(_ source: TVTouchSource) {
    withPull(source) { $0.cancel() }
  }

  /// The right trigger's depth (a game controller).
  func trigger(_ depth: Double, at t: TimeInterval) {
    guard check == nil else { return }
    guard let event = triggerPull.update(depth, at: t) else { return }
    switch event {
    case .began(let at):
      guard canThrow, timed == nil else {
        triggerPull.cancel()
        return
      }
      trigger = true
      timedLast = nil
      hint = ""
      timed = TriggerPull.stroke(at: at)
      bump()
    case .moved(let d):
      guard var s = timed, s.phase == .pull else { return }
      s.track(y: TriggerPull.y(d))
      timed = s
    case .letGo(let d, let at):
      guard var s = timed, s.phase == .pull else { return }
      s.track(y: TriggerPull.y(d))
      timed = s
      letGo(at: at)
    }
  }

  /// A press, at its own time. True when the play screen used it.
  @discardableResult func press(_ p: TVPress, at t: TimeInterval, from source: TVPressSource = .command) -> Bool {
    // one click arrives twice where two sources report it: the second report is dropped,
    // unless the first took a click on the ring for the middle (a finger off the pad reads
    // as its middle) and this one names the direction. Presses from one source all count,
    // however quick.
    if let last = lastPress, last.from != source, abs(t - last.at) < Self.sameClick {
      if p == last.kind { return true }
      let direction: Set<TVPress> = [.left, .right, .up, .down]
      if direction.contains(last.kind), p == .select { return true }
    }
    lastPress = (t, p, source)
    leaveAsked = nil
    if let check { return checkPress(p, check, at: t) }
    // while the swing sweeps, any click is the release
    if timed?.phase == .swing {
      release(at: t)
      return true
    }
    guard let s = session else { return false }
    do {
      switch p {
      case .left, .right:
        guard canThrow, timed == nil else { return false }
        try change(setting, by: p == .right ? 1 : -1, s)
      case .up, .down, .next, .previous:
        guard canThrow, timed == nil else { return false }
        let all = TVSetting.allCases
        let i = all.firstIndex(of: setting) ?? 0
        let step = (p == .down || p == .next) ? 1 : -1
        // up and down stop at the list's ends; Play/Pause goes round
        setting =
          (p == .next || p == .previous)
          ? all[(i + step + all.count) % all.count] : all[max(0, min(all.count - 1, i + step))]
        hint = ""
      case .select:
        try moveOn(s)
      }
    } catch { message = String(describing: error) }
    bump()
    return true
  }

  /// Left or right on a set-up row: the next target across the screen, the arc lower or
  /// higher, the tilt or spin left or right, the stance along the line.
  private func change(_ row: TVSetting, by step: Int, _ s: PitchSession) throws {
    switch row {
    case .aim: try s.stepTarget(step, size: size)
    case .arc: try s.adjustPlan(arc: true, step: step)
    case .side: try s.adjustPlan(arc: false, step: step)
    case .stand: try s.standStep(dx: Double(step) * StandPad.keyStep, dy: 0)
    }
  }

  /// A set-up row's name and value as the list shows them.
  func row(_ r: TVSetting) -> (name: String, value: String) {
    guard let s = session else { return ("", "") }
    switch r {
    case .aim:
      let king = s.need?.setup?.kingShot == true || s.need?.kind == "togo"
      return (
        TVPlayWords.aim,
        s.need?.setup?.projectile == "kubb" ? TVPlayWords.aimRing : (king ? TVPlayWords.aimKing : TVPlayWords.aimKubb)
      )
    case .arc:
      let words = s.arcTitle.split(separator: " ", maxSplits: 1).map(String.init)
      return (words.first ?? "ARC", words.count > 1 ? words[1] : "")
    case .side:
      let words = PlanScale.sideLabel(s.sideStep ?? 0, kubb: s.throwsKubb).split(separator: " ", maxSplits: 1)
        .map(String.init)
      return (words.first ?? "TILT", words.count > 1 ? words[1] : "0")
    case .stand:
      let p = s.standPoint
      return (TVPlayWords.stand, StandPad.text(x: p.x, y: p.y, aim: s.standAim))
    }
  }

  /// The set-up list shows: the person's turn with nothing being thrown.
  var showsSetup: Bool { check == nil && canThrow && timed == nil && session?.playing == false }

  /// SELECT where nothing is being thrown: a throw in the air comes down, the computer's
  /// turn is skipped, a finished match plays again. (The turn's hand-off is a cue that
  /// asks for nothing: `PitchSession.handoffCues`.)
  private func moveOn(_ s: PitchSession) throws {
    if s.playing {
      try s.skipPlayback()
    } else if s.need?.kind == "over", kind?.isMatch == true {
      try startMatch(s, name: PlayerName.load(.standard, names: s.names))
      clearStroke()
    } else if s.computerTurn || s.need?.cpu == true {
      if s.raiseShowing { try s.skipRaise() }
      try s.skipComputer()
    } else if canThrow {
      hint = trigger ? TVPlayWords.squeeze : TVPlayWords.swipe
    }
  }

  /// Menu: the check's way back, practice's way out, and in a match a second press within
  /// 3 s (a match is not kept: leaving ends it). True when the play screen should go.
  func menu() -> Bool {
    let now = Self.now()
    if let check {
      switch check {
      case .done:
        // Menu on the result: measure again
        self.check = .intro
        bump()
        return false
      default:
        // the check before a first throw is required: Menu leaves for the start
        return true
      }
    }
    guard kind?.isMatch == true, session?.need?.kind != "over" else { return true }
    if let asked = leaveAsked, now - asked < 3 { return true }
    leaveAsked = now
    bump()
    return false
  }

  // MARK: - The throw

  /// The person may throw now.
  var canThrow: Bool {
    guard let s = session, check == nil else { return false }
    return s.canAim && s.handoff == nil
  }

  private func letGo(at t: TimeInterval) {
    guard var s = timed, s.phase == .pull else { return }
    strokeFrom = nil
    if s.start(at: t) {
      timed = s
    } else {
      timed = nil
      timedLast = (TimedThrow.words(.pull, offMs: nil), s.back, nil, Self.now())
      if s.back > 2 { hint = trigger ? "Squeeze further, then let go." : "Swipe further down, then lift." }
    }
    bump()
  }

  /// The click on the swing, judged at its own time less this TV's lag, before the throw's
  /// samples are made.
  private func release(at t: TimeInterval) {
    guard let s = timed, s.phase == .swing, let session else { return }
    timed = nil
    let judged = t - (TVLatency.stored ?? 0)
    let r = s.release(at: judged)
    var off: Double?, stop: Double?
    if case .thrown(_, let at) = r {
      stop = at
      off = s.offMs(stop: at, releaseLo: session.dial.releaseLo, releaseHi: session.dial.releaseHi)
    }
    timedLast = (TimedThrow.words(r, offMs: off), s.back, stop, Self.now())
    switch r {
    case .early: hint = "Too early: wait for the solid mark."
    case .late: hint = trigger ? "Too late: press sooner." : "Too late: click sooner."
    case .pull: hint = ""
    case .thrown(let back, let at):
      guard canThrow, let id = session.beginMeterInput() else { break }
      do {
        if try session.applyTimedThrow(back: back, stop: at, contact: id) { hint = "" }
      } catch { message = String(describing: error) }
    }
    bump()
  }

  private func clearStroke() {
    timed = nil
    timedLast = nil
    strokeFrom = nil
    remote.cancel()
    padPull.cancel()
    triggerPull.cancel()
    hint = ""
  }

  /// Each frame: a swing past twelve o'clock with no click is let down, a stroke the match
  /// no longer waits for is dropped, the last words go.
  private func stepTimed(_ now: TimeInterval) {
    guard let s = timed else {
      if let last = timedLast, now - last.at >= ThrowHud.tune.words {
        timedLast = nil
        bump()
      }
      return
    }
    if !canThrow {
      timed = nil
      strokeFrom = nil
      remote.cancel()
      padPull.cancel()
      bump()
    } else if s.late(at: now - (TVLatency.stored ?? 0)) {
      timed = nil
      strokeFrom = nil
      remote.cancel()
      padPull.cancel()
      timedLast = (TimedThrow.words(.late, offMs: nil), s.back, nil, now)
      hint = trigger ? "Too late: press sooner." : "Too late: click sooner."
      bump()
    }
  }

  // MARK: - Each frame

  /// One display frame: the match moves on (the computer plays its turn), a turn's card is
  /// put away after a moment, the stroke is watched, the check runs. True when the picture
  /// changed.
  func frame(_ dt: Double, size: CGSize) -> Bool {
    if size.width > 0 { self.size = size }
    let now = Self.now()
    if let check {
      if case .running(let c) = check, c.done(at: now) {
        if let r = c.result {
          TVLatency.stored = r.correction
          self.check = .done(r)
        } else {
          self.check = .failed
        }
        bump()
      }
      return true
    }
    if let asked = leaveAsked, now - asked >= 3 {
      leaveAsked = nil
      bump()
    }
    guard let s = session else { return false }
    // the player's own side's view (engine 1.4.0 `setView`, as the iPhone's board): the
    // computer's throws come from the TV camera (engine 1.13.2 `watch`, PitchSession's
    // `watchCamera`), or the end camera under Reduce Motion; sent again only on a change
    if kind?.isMatch == true, size.width > 0 {
      s.reduceMotion = UIAccessibility.isReduceMotionEnabled
      s.sideView(size: size, safe: Self.safe)
    }
    var drew = false
    do {
      var left = max(0, dt)
      repeat {
        let step = min(left, 0.05)
        if try s.tick(step) { drew = true }
        left -= step
      } while left > 0.0001
    } catch { message = String(describing: error) }
    stepTimed(now)
    if countedOpen, s.need?.kind == "over" {
      countedOpen = false
      AppCounter.shared.count(.action(s.need?.kid == true ? .matchFinishedKid : .matchFinishedSolo))
      bump()
    }
    // the session is not observable: the overlay is told when what it shows has moved on
    // (the computer's throws, the score, the turn), not every frame
    let shown = ([title, counts ?? "", line, help] + TVSetting.allCases.map { "\(row($0))" }).joined(separator: "\n")
    if shown != overlayShown {
      overlayShown = shown
      bump()
    }
    defer { boardChanged = false }
    return drew || timed != nil || boardChanged
  }

  // MARK: - The latency check

  private func checkPress(_ p: TVPress, _ c: Check, at t: TimeInterval) -> Bool {
    guard p == .select else { return true }
    switch c {
    case .intro, .failed:
      check = .running(LatencyCheck(start: t))
    case .running(var lc):
      lc.click(at: t)
      check = .running(lc)
    case .done:
      check = nil
      if kind == nil { onLeave() }
    }
    bump()
    return true
  }

  /// The check's meter now: the arm sweeping past the mark, or nil between passes.
  func checkDial(at now: TimeInterval) -> DialState? {
    guard case .running(let c) = check else { return nil }
    return LatencyCheck.dial(arm: c.arm(at: now) ?? LatencyCheck.tune.from)
  }

  // MARK: - What the overlay shows

  /// The meter and its words now: while a stroke is live, the release's arm a moment after
  /// it, and faintly on the person's turn so the remote's swipe has somewhere to go.
  func hud(at now: TimeInterval) -> (dial: DialState, words: [String], alpha: Double)? {
    guard let s = session, check == nil else { return nil }
    let dial = s.dial
    let distance = MeterWords.distance(s.distance)
    if let stroke = timed {
      let d = dial.timed(stroke, arm: stroke.arm(at: now))
      return (d, [TVPlayWords.words(d.prompt, trigger: trigger), distance].compactMap { $0 }, 1)
    }
    if let last = timedLast {
      let since = now - last.at
      let alpha = last.stop == nil ? (since < ThrowHud.tune.words ? 1 : 0) : Double(ThrowHud.fade(since: since))
      if alpha > 0 {
        var shown = dial
        if let stop = last.stop, since < ThrowHud.tune.hold {
          shown = dial.drawn(phase: "swinging", arm: stop, back: last.back, prompt: nil)
        }
        let words = since < ThrowHud.tune.words ? TVPlayWords.words(last.words, trigger: trigger) : nil
        return (shown, [words, distance].compactMap { $0 }, alpha)
      }
    }
    guard canThrow, !s.playing else { return nil }
    let idle = dial.drawn(phase: "winding", arm: 0, back: 0, prompt: nil)
    return (idle, [TVPlayWords.words(ThrowHud.summonWords, trigger: trigger), distance].compactMap { $0 }, 0.6)
  }

  /// The words over the pitch: the title, the turn's line, the help.
  var title: String {
    guard let s = session, let kind else { return "" }
    if case .practice = kind { return "Practice" }
    let n = s.need
    if let w = n?.winner { return "\(w.winnerName) wins" }
    guard let turn = n?.turn else { return "" }
    let setup = n?.setup
    return HeaderWords.line(
      turn: turn, n: setup?.n, of: setup?.of, projectile: setup?.projectile, watching: false, at: s.railAt,
      thrower: setup?.thrower)
  }

  var counts: String? {
    guard let s = session, kind?.isMatch == true, let n = s.need, let a = n.standing?["A"], let b = n.standing?["B"] else {
      return nil
    }
    let teams = n.teams ?? [:]
    return HeaderWords.counts(a: a, b: b, teamA: teams["A"] ?? "You", teamB: teams["B"] ?? "Computer")
  }

  var line: String {
    guard let s = session else { return "" }
    if let m = message { return m }
    if let r = s.result?.headline { return r }
    if let h = s.handoff ?? s.cue { return HandoffWords.title(h, own: h.to == "A") }
    let n = s.need
    switch n?.kind {
    case "over": return n?.how ?? ""
    case "togo": return s.togoToThrow ? "Your throw to go: at the king" : "The computer's throw to go"
    case "raise": return n?.cpu == true ? "The computer raises" : "Raising the kubb"
    case "punish": return n?.cpu == true ? "The computer places a kubb" : "Placing the punishment kubb"
    case "throw":
      if n?.cpu == true { return "The computer throws" }
      if n?.setup?.kingShot == true { return "The king shot" }
      return s.need?.setup?.projectile == "kubb" ? "Throw the kubb into their half" : "Your throw"
    default: return ""
    }
  }

  /// The help under the line: what the remote does now.
  var help: String {
    guard let s = session else { return "" }
    if leaveAsked != nil { return TVPlayWords.menuAgain }
    if !hint.isEmpty { return hint }
    if s.need?.kind == "over" { return TVPlayWords.selectAgain }
    if canThrow, timed == nil { return "" }
    if s.computerTurn || s.need?.cpu == true || s.playing { return TVPlayWords.selectSkip }
    return ""
  }

  // MARK: - Game controllers

  /// Every game controller's right trigger, now and as they connect.
  private func watchControllers() {
    for c in GCController.controllers() { attach(c) }
    connectObserver = NotificationCenter.default.addObserver(
      forName: .GCControllerDidConnect, object: nil, queue: .main
    ) { [weak self] _ in
      // the one that connected is among them; those already watched are passed over
      MainActor.assumeIsolated {
        for c in GCController.controllers() { self?.attach(c) }
      }
    }
  }

  private func attach(_ c: GCController) {
    guard !controllers.contains(where: { $0 === c }) else { return }
    if let pad = c.extendedGamepad {
      controllers.append(c)
      pad.rightShoulder.pressedChangedHandler = { [weak self, weak c] _, _, pressed in
        MainActor.assumeIsolated {
          guard let self, pressed else { return }
          self.press(.next, at: Self.eventTime(c?.physicalInputProfile.lastEventTimestamp), from: .controller)
        }
      }
      pad.leftShoulder.pressedChangedHandler = { [weak self, weak c] _, _, pressed in
        MainActor.assumeIsolated {
          guard let self, pressed else { return }
          self.press(.previous, at: Self.eventTime(c?.physicalInputProfile.lastEventTimestamp), from: .controller)
        }
      }
      pad.rightTrigger.valueChangedHandler = { [weak self, weak c] _, value, _ in
        MainActor.assumeIsolated {
          guard let self else { return }
          self.trigger(Double(value), at: Self.eventTime(c?.physicalInputProfile.lastEventTimestamp))
        }
      }
    } else if let micro = c.microGamepad {
      // the Siri Remote: its clickpad as absolute positions, and its click. A finger is on
      // the pad while the dpad is off (0, 0): the touch surface's own report is the click on
      // a real remote, not the finger (PadTouch), so it is not read.
      controllers.append(c)
      micro.reportsAbsoluteDpadValues = true
      micro.allowsRotation = false
      micro.dpad.valueChangedHandler = { [weak self, weak c] _, x, y in
        MainActor.assumeIsolated {
          guard let self else { return }
          let t = Self.eventTime(c?.physicalInputProfile.lastEventTimestamp)
          self.padEvent(self.pad.dpad(x: Double(x), y: Double(y), touched: nil), at: t)
        }
      }
      micro.buttonA.pressedChangedHandler = { [weak self, weak c, weak micro] _, _, pressed in
        MainActor.assumeIsolated {
          guard let self, pressed else { return }
          // the clickpad clicks as one button: where the finger is says which part of it
          let kind = Self.click(x: Double(micro?.dpad.xAxis.value ?? 0), y: Double(micro?.dpad.yAxis.value ?? 0))
          self.press(kind, at: Self.eventTime(c?.physicalInputProfile.lastEventTimestamp), from: .controller)
        }
      }
      micro.buttonX.pressedChangedHandler = { [weak self, weak c] _, _, pressed in
        MainActor.assumeIsolated {
          guard let self, pressed else { return }
          self.press(.next, at: Self.eventTime(c?.physicalInputProfile.lastEventTimestamp), from: .controller)
        }
      }
    }
  }

  /// A click on the Siri Remote's clickpad where the finger is (the pad's absolute dpad, -1
  /// to 1, up positive): its ring's edges are directions, its middle the select.
  nonisolated static func click(x: Double, y: Double) -> TVPress {
    guard max(abs(x), abs(y)) >= edge else { return .select }
    if abs(x) >= abs(y) { return x > 0 ? .right : .left }
    return y > 0 ? .up : .down
  }
  /// How far out on the pad a click is the ring's, not the middle's.
  nonisolated static let edge = 0.6

  private func padEvent(_ e: PadTouch.Event?, at t: TimeInterval) {
    switch e {
    case .began(let y)?: touch(.began, y: y, at: t, from: .pad)
    case .moved(let y)?: touch(.moved, y: y, at: t, from: .pad)
    case .ended(let y)?:
      touch(.moved, y: y, at: t, from: .pad)
      touch(.ended, y: y, at: t, from: .pad)
    case nil: break
    }
  }

  /// A controller's event time on the system clock the swing runs on; the time it arrived
  /// where the controller's own stamp is not on that clock.
  static func eventTime(_ stamp: TimeInterval?) -> TimeInterval {
    let now = now()
    guard let stamp, abs(stamp - now) < 1 else { return now }
    return stamp
  }
}
