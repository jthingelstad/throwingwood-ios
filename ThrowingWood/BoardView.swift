import KubbRenderer
import UIKit

@MainActor final class BoardView: UIView {
  let pitch: PitchSession
  private let model: GameModel
  private var display: CADisplayLink?, previous: CFTimeInterval?
  private var active = false
  /// `summon`: a press on the pitch waiting to see whether it pulls down (the throw) or
  /// is a tap or another drag (the aim). `two`: two fingers walking the stance.
  private enum Gesture { case aim, summon, pull, stance, raise, punishment, two }
  private var gesture: Gesture?
  private var tracking: UITouch?
  /// The timed throw (TimedThrow.swift, the one throw since 2026-12-03): the pull while the
  /// finger is down, then the swing let go and sweeping, waiting for the tap. Each holds
  /// its meter contact until the tap throws or the throw is let down. Judged only on
  /// `UITouch.timestamp`, never a frame's time.
  private var pull: (stroke: TimedThrow, contact: UInt64)?
  private var swing: (stroke: TimedThrow, contact: UInt64)?
  /// The last tap's or let-down's words, the arm it stopped at, and when (the web's
  /// timedLast): the words stay 3 s, the arm 1.2 s.
  private var timedLast: (words: String?, back: Double, stop: Double?, at: CFTimeInterval)?
  /// The heads-up display's bar (ThrowHud.swift), summoned where the pull started; kept
  /// while the tap's arm is held and fading.
  private var hudBar: LinearMeter?
  /// When the press that may summon it landed (`UITouch.timestamp`).
  private var startTime: TimeInterval = 0
  /// Two fingers walking the stance: each finger's last place.
  private var twoAt: [ObjectIdentifier: CGPoint] = [:]
  /// Fingers on the watcher's free camera, at their last place (one turns and tilts,
  /// two pinch, twist and slide).
  private var freeTouches: [(touch: UITouch, at: CGPoint)] = []
  private var startPoint = CGPoint.zero, moved = false
  /// The press landed on the target's ring and has not yet moved past the slop: a pull
  /// mostly down from it is the throw, a tap or any other drag aims (`PressMove`).
  private var ringPull = false
  private var lastAimPoint = CGPoint.zero
  /// The lying kubb as drawn when a press landed on it: the press may tip it up (RaiseTouch).
  private var raiseShape: RaiseTouch.Geometry?
  /// This press picked another lying kubb (engine 1.4.0): a tap only picks it.
  private var pickedOnPress = false
  private var meterChanged = false
  /// The nudge (ThrowNudge.swift): when the player is stuck on their own throw.
  private var nudge = NudgeTrigger(thrown: UserDefaults.standard.integer(forKey: "pitch.throwsMade"))
  private var nudgeClock: CFTimeInterval?
  private var nudgeShow = (show: false, t: 0.0, alpha: 0.0)
  private var nudgeAim = false, nudgeWasEligible = false
  private var nudgeWake: Timer?
  #if targetEnvironment(simulator)
    private var reviewNudge: Double?
    /// A review still with the finger held on the meter (wind, drivemeterwound).
    private var reviewHeld = false
  #endif
  #if targetEnvironment(simulator)
    private var reviewReady = false, signalled = false
    private let reviewMode = ProcessInfo.processInfo.environment["PITCH_REVIEW"]
    private let matchReview = ProcessInfo.processInfo.environment["MATCH_REVIEW"]
    private var timing = FrameTiming()
    private var neighbourTiming = NeighbourTiming()
    /// The neighbours' timing run draws the frame again off the screen, with and without
    /// the live field.
    func drawForTiming(_ ctx: CGContext, look: String, reduced: Bool, live: Bool) {
      PitchRenderer.draw(
        in: ctx, size: bounds.size, camera: pitch.shownCamera, scene: pitch.scene, look: look,
        effects: pitch.effects, time: pitch.lookTime, reduced: reduced,
        neighbours: live ? model.neighbours.drawn(turned: pitch.scene.neighboursTurned) : nil, scenery: true)
    }
    var timingNeighbours: TournamentNeighbours { model.neighbours }
    var timingRate: Int { window?.windowScene?.screen.maximumFramesPerSecond ?? 60 }
  #endif

  static let practiceWords =
    "Practice pitch. " + MeterPlace.howTo

  /// What VoiceOver reads for the pitch: only where the pitch itself is the screen
  /// (practice). In a match its drawn controls are read through MatchScreen's readers, in
  /// order; behind home, a card or a lobby it is scenery, and no element at all.
  override var isAccessibilityElement: Bool {
    get { Self.spoken(model.screen) != nil }
    set {}
  }
  override var accessibilityLabel: String? {
    get { Self.spoken(model.screen) }
    set {}
  }
  static func spoken(_ screen: GameModel.Screen) -> String? {
    switch screen {
    case .practice: practiceWords
    default: nil
    }
  }

  init(pitch: PitchSession, model: GameModel) {
    self.pitch = pitch
    self.model = model
    super.init(frame: .zero)
    isOpaque = true
    backgroundColor = .systemBackground
    contentMode = .redraw
  }
  required init?(coder: NSCoder) { nil }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if let window {
      contentScaleFactor = min(window.traitCollection.displayScale, 2)
      startIfActive()
    } else {
      stop()
    }
  }
  func setActive(_ value: Bool) {
    guard active != value else { return }
    active = value
    if active { startIfActive() } else { stop() }
  }
  private func startIfActive() {
    guard active, window != nil, display == nil else { return }
    let link = CADisplayLink(target: self, selector: #selector(frame(_:)))
    link.preferredFrameRateRange = fullRate
    calmed = false
    link.add(to: .main, forMode: .common)
    display = link
  }
  private var fullRate: CAFrameRateRange {
    let maxRate = Float(window?.windowScene?.screen.maximumFramesPerSecond ?? 60)
    return CAFrameRateRange(minimum: min(60, maxRate), maximum: maxRate, preferred: maxRate)
  }
  /// The frame rate while only the neighbours move (nothing of the player's): 30 a
  /// second, which their throws read well at, for a phone's battery.
  static let calmRate = CAFrameRateRange(minimum: 20, maximum: 30, preferred: 30)
  private var calmed = false
  private func calm(_ on: Bool) {
    #if targetEnvironment(simulator)
      if matchReview == "neighbourstiming" { return }  // measured at the full rate
    #endif
    guard on != calmed, let display else { return }
    calmed = on
    display.preferredFrameRateRange = on ? Self.calmRate : fullRate
  }
  func wake() {
    nudgeWake?.invalidate()
    nudgeWake = nil
    #if targetEnvironment(simulator)
      if reviewReady && (matchReview != nil || (reviewMode != nil && reviewMode != "timing")) {
        return
      }
    #endif
    if display?.isPaused == true {
      previous = nil
      display?.isPaused = false
    }
  }
  func stop() {
    display?.invalidate()
    display = nil
    previous = nil
    // time away (the menu, the app in the background) is not time spent stuck
    nudgeWake?.invalidate()
    nudgeWake = nil
    nudgeClock = nil
    nudgeWasEligible = false
    cancel()
    pitch.cancelHeld()
  }
  private func cancel() {
    dropTimed()
    if gesture == .raise {
      pitch.raiseCancel()
      setNeedsDisplay()
    }
    raiseShape = nil
    tracking = nil
    freeTouches = []
    twoAt = [:]
    gesture = nil
  }
  /// Let the pull or the pending swing go, throwing nothing.
  private func dropTimed() {
    guard pull != nil || swing != nil else { return }
    let contacts = [pull?.contact, swing?.contact].compactMap { $0 }
    pull = nil
    swing = nil
    for c in contacts where pitch.isMeterContact(c) { run { try pitch.cancelInput() } }
    nudge.pressEnded(thrown: false)
    setNeedsDisplay()
  }
  private func run(_ action: () throws -> Void) {
    do {
      try action()
      model.refresh()
      setNeedsDisplay()
    } catch {
      model.error = error.localizedDescription
      display?.invalidate()
      display = nil
    }
  }
  @objc private func frame(_ link: CADisplayLink) {
    let now = link.targetTimestamp
    let dt = previous.map { now - $0 } ?? (now - link.timestamp)
    previous = now
    #if targetEnvironment(simulator)
      if ProcessInfo.processInfo.environment["ONLINE_REVIEW"] == "flight", pitch.playing {
        if !reviewReady {
          reviewReady = true
          run { for _ in 0..<22 { try model.online?.tick(1.0 / 60) } }
        }
        link.isPaused = true
        return
      }
      if let mode = matchReview, !bounds.isEmpty {
        // a landscape review prepares nothing until the screen has turned
        if !ReviewOrientation.settled(bounds.size) { return }
        if !reviewReady {
          reviewReady = true
          run {
            // the player's side view for this screen before anything is prepared (a held
            // raise camera, a drag on its kubb, a throw that plays without a draw between)
            pitch.sideView(size: bounds.size, safe: insets)
            if mode == "flight" { try prepareReview("flight") }
            if mode == "ring" {
              // Techno's floor: the throw played on until a ring is part way grown
              try prepareReview("flight")
              for _ in 0..<600 where pitch.playing {
                if let age = pitch.ringAges.first, age > 0.28 { break }
                try pitch.tick(1.0 / 60)
              }
            }
            if mode == "spin" {
              // a kubb drilled at SPIN's most, frozen while it turns too fast to show
              try prepareReview("flight")
              for _ in 0..<300 where pitch.playing && !pitch.spinsFast { try pitch.tick(1.0 / 60) }
            }
            if mode == "verdict" { try prepareReview("rest") }
            if mode == "verdictaim" {
              // the verdict still up over the next aim, untouched: where it stands there
              try prepareReview("rest")
              for _ in 0..<2000 where pitch.playing { try pitch.tick(1.0 / 60) }
            }
            if mode == "plan" {
              try pitch.togglePlan()
              for _ in 0..<90 { try pitch.tick(1.0 / 60) }
            }
            if mode == "computer" { for _ in 0..<32 { try pitch.tick(1.0 / 60) } }
            if mode == "raisetip" {
              // a watched automatic raise frozen RAISE_AT s in (0.3: its first kubb half up)
              let at = Double(ProcessInfo.processInfo.environment["RAISE_AT"] ?? "") ?? 0.3
              for _ in 0..<Int((at * 60).rounded()) { try pitch.tick(1.0 / 60) }
            }
            if mode.hasPrefix("neighbours") {
              // the Tournament's field run on until a neighbour's throw is half way and in
              // view: the thrower's view, or the watcher's wide view (neighbourswide)
              // neighboursflight: the player's own baton in the air (the flight camera)
              if mode == "neighboursflight" { try prepareReview("flight") }
              if mode == "neighbourswide" {
                pitch.watching = true
                try pitch.watchWide(size: bounds.size, safe: insets)
                pitch.dismissHandoff()
              }
              model.syncNeighbours()
              for _ in 0..<(60 * 240) {
                model.neighbours.tick(1.0 / 60)
                model.neighbours.drain()
                if model.neighbours.throwInView(size: bounds.size, session: pitch) { break }
              }
            }
            // the nudge frozen a second in, the draw back, beside the plan's sliders
            if mode == "nudge" { reviewNudge = 1.0 }
            if mode == "raisedrag", let g = pitch.raiseGeometry(in: bounds.size) {
              // a finger tipping the kubb up toward end 2, past half way: that end lit
              let a = g.caps[0], b = g.caps[1]
              let l = max(1, hypot(b.x - a.x, b.y - a.y))
              let go = max(RaiseTouch.travelMin, l * RaiseTouch.travelK) * 0.7
              let from = CGPoint(x: a.x + (b.x - a.x) * 0.3, y: a.y + (b.y - a.y) * 0.3)
              try pitch.raiseDrag(
                g, from: from, to: CGPoint(x: from.x + (b.x - a.x) / l * go, y: from.y + (b.y - a.y) / l * go))
            }
            if mode == "punishwhy", let at = pitch.groundPoint(x: 2.4, y: 0.15, in: bounds.size) {
              // the kubb dragged beside the near right stake: refused, with the reason
              try pitch.movePunishment(to: at, size: bounds.size)
            }
            if mode == "raiserefused", let i = pitch.need?.ends?.firstIndex(where: { $0.ok == false }) {
              // a tap on the end the rules refuse: nothing sent, the allowed end lit
              try pitch.raiseTap(i)
            }
            if mode == "stand" {
              // STAND open, a finger held on it toward the right and back: the caption says where
              try pitch.tapPlate(.stand)
              // REVIEW_STAND "fx,fy;fx,fy...": the press and the moves after it, each sent as
              // a frame sends it (the king warning's pictures walk onto the king's line and off)
              let places = (ProcessInfo.processInfo.environment["REVIEW_STAND"] ?? "0.8,0.75")
                .split(separator: ";").compactMap { p -> (Double, Double)? in
                  let f = p.split(separator: ",").compactMap { Double($0) }
                  return f.count == 2 ? (f[0], f[1]) : nil
                }
              for (i, (fx, fy)) in places.enumerated() {
                pitch.stand(fx: fx, fy: fy, phase: i == 0 ? .down : .move)
                for _ in 0..<3 { try pitch.tick(1.0 / 60) }
              }
              model.refresh()
            }
            if mode.hasPrefix("drive") { try prepareDrive(mode) }
            if mode == "cpuwatch" || mode == "cpuraisehand" {
              // the computer's throw watched from the player's end (engine 1.4.1's eyes on
              // the baseline, turning with the throw), frozen CPU_AT of the way through the
              // recording; cpuraisehand: on to the player's own raise by hand after it
              pitch.dismissHandoff()
              for _ in 0..<3000 where !pitch.playing && pitch.need?.cpu == true {
                try pitch.tick(1.0 / 60)
                pitch.dismissHandoff()
              }
              if mode == "cpuwatch" {
                let at = Double(ProcessInfo.processInfo.environment["CPU_AT"] ?? "") ?? 0
                for _ in 0..<1200 where pitch.playing && (pitch.playbackProgress ?? 1) < at { try pitch.tick(1.0 / 60) }
              } else {
                for _ in 0..<12000 where !(pitch.need?.kind == "raise" && pitch.need?.cpu != true && !pitch.playing && !pitch.raiseShowing) {
                  try pitch.tick(1.0 / 60)
                  pitch.dismissHandoff()
                  // a throw of the player's own between: thrown for them
                  if pitch.canAim { try reviewSwing(back: nil) }
                }
              }
            }
            if mode == "cpuraise" {
              // engine 0.16's own raises watched: the inkast fixture's two kubbs thrown
              // in, the computer raising them (setup.settled), frozen STOOD_AT s into it
              for _ in 0..<12 where pitch.raiseWatch != .engine {
                for _ in 0..<2400 where !pitch.canAim && pitch.raiseWatch != .engine { try pitch.tick(1.0 / 60) }
                if pitch.raiseWatch == .engine { break }
                try reviewSwing(back: nil)
              }
              // STOOD_AT: how far through the whole show, 0 to 1
              let at = Double(ProcessInfo.processInfo.environment["STOOD_AT"] ?? "") ?? 0.5
              for _ in 0..<600 where (pitch.engineRaiseProgress ?? 1) < at { try pitch.tick(1.0 / 60) }
            }
            if mode == "arc" || mode == "tilt" {
              // The plate open, a finger held on its slider three quarters along: the
              // side view eases in.
              try pitch.tapPlate(mode == "arc" ? .arc : .tilt)
              pitch.slide(mode == "arc" ? .arc : .side, to: 0.75, phase: .down)
              for _ in 0..<90 { try pitch.tick(1.0 / 60) }
            }
          }
        }
        // the neighbours' cost (neighbourstiming): the match stays live, the frames run on
        if mode != "neighbourstiming" {
          link.isPaused = true
          return
        }
      }
      if let mode = reviewMode, !bounds.isEmpty {
        if !ReviewOrientation.settled(bounds.size) { return }
        if !reviewReady {
          reviewReady = true
          run { try prepareReview(mode) }
          if mode != "timing" { link.isPaused = true }
          return
        }
        if mode != "timing" { return }
      }
    #endif
    #if targetEnvironment(simulator)
      let start = CACurrentMediaTime()
      if reviewMode == "timing", pitch.result != nil { timing.finish() }
    #endif
    do {
      let ticked = try model.online?.tick(dt) ?? pitch.tick(dt)
      // the Tournament's neighbours: the match clock moves on with this frame, and their own
      // queue is asked for the next beats (never waited on here)
      model.syncNeighbours()
      model.neighbours.tick(dt)
      // their sounds, quiet and far, as heard from this board's camera (under SOUND)
      model.feedback.neighbours(model.neighbours.sounds(session: pitch))
      // drawn again only for what changes on the screen
      let neighboursMoved = !bounds.isEmpty && model.neighbours.needsDraw(size: bounds.size, session: pitch)
      // the Tournament's neighbours, or scenery that moves on its own (FullerScenes.swift):
      // drawn on at the calm rate while nothing of the player's moves
      let sceneryMoving = !UIAccessibility.isReduceMotionEnabled && PitchRenderer.sceneryMoves(model.shownScene)
      let neighboursLive = model.neighbours.running || sceneryMoving
      // the turn moved on, the side view or a plate opened: the pull or swing is let go
      if let c = pull?.contact ?? swing?.contact, !pitch.isMeterContact(c) || pitch.openPlate != nil {
        cancel()
      }
      // the swing past twelve o'clock with no tap: let down (too late)
      if let s = swing, s.stroke.late(at: CACurrentMediaTime()) {
        timedLast = (TimedThrow.words(.late, offMs: nil), s.stroke.back, nil, CACurrentMediaTime())
        dropTimed()
      }
      stepNudge()
      let busy = ticked || nudgeShow.show || meterChanged || timedLive
      meterChanged = false
      // only the neighbours moving: a calmer frame rate (Neighbours.swift)
      calm(!busy && gesture == nil && !pitch.playing && pitch.result == nil && !pitch.wantsFrames && neighboursLive)
      // moving scenery is drawn on whether or not the neighbours moved this frame (the
      // Tournament's flags wave while its pitches stand still)
      if (neighboursMoved || sceneryMoving) && !busy { setNeedsDisplay() }
      if busy {
        if pitch.playing { gesture = nil }
        model.refresh()
        setNeedsDisplay()
        #if targetEnvironment(simulator)
          if reviewMode == "timing", pitch.playing, pitch.result == nil { timing.tick(start) }
        #endif
      } else if gesture == nil && !pitch.playing && pitch.result == nil && !pitch.wantsFrames && !neighboursLive {
        link.isPaused = true
        previous = nil
        // sleep until the nudge would start
        if nudgeEligible {
          nudgeWake = Timer.scheduledTimer(withTimeInterval: max(0.05, nudge.untilWanted), repeats: false) {
            [weak self] _ in MainActor.assumeIsolated { self?.wake() }
          }
        }
      }
    } catch {
      model.error = error.localizedDescription
      stop()
    }
  }

  /// The timed throw is drawn moving: a pull, a swing, or the last words still up.
  private var timedLive: Bool {
    pull != nil || swing != nil || timedLast.map { CACurrentMediaTime() - $0.at < 3 } == true
  }

  /// Is the player's own throw waiting, with nothing between them and the meter?
  private var nudgeAimWanted: Bool {
    (model.screen == .practice || model.screen == .match) && pitch.canAim && pitch.handoff == nil
  }
  /// The idle hint's trigger (NudgeTrigger: a new device after 8 s, any after 30 s idle,
  /// or two fumbles) shows the ghost of the one throw (ThrowGhost.swift, the web's
  /// drawGhostOn since PR 240 at bd93041) while the player's throw waits untouched.
  private var nudgeEligible: Bool {
    pull == nil && swing == nil && nudgeAimWanted && !pitch.showsSide && tracking == nil
      && pitch.held == nil && !pitch.standHeld && pitch.dial.phase == "idle"
  }
  /// Time passing for the nudge, on the wall clock (the display link sleeps).
  private func stepNudge() {
    let now = CACurrentMediaTime()
    let eligible = nudgeEligible
    // The trigger counts time only while eligible, and fades the ghost out on
    // the time it is given while it is not. The link may have slept through an
    // interval the nudge had no business in (the side view open): the first
    // eligible step after it would otherwise count all of that as time stuck.
    let dt = eligible && !nudgeWasEligible ? 0 : nudgeClock.map { now - $0 } ?? 0
    nudgeClock = now
    nudgeWasEligible = eligible
    // a held slider or STAND is input too: the wait starts again after it
    if pitch.held != nil || pitch.standHeld { nudge.input() }
    let aim = nudgeAimWanted
    if aim && !nudgeAim { nudge.aimBegan() }
    nudgeAim = aim
    let was = nudgeShow
    nudgeShow = nudge.step(dt, eligible: eligible)
    if nudgeShow.show || was.show { setNeedsDisplay() }
  }

  /// The minimap's frame (the 1.0 design, "Minimap: one home"): under the header's
  /// right end upright, under the header as measured; on its side, WideLayout.plan's
  /// (at the tray's edge on an iPad; nil where a narrow window has no room for it).
  static func minimapFrame(model: GameModel, size: CGSize, safe: ScreenInsets) -> CGRect? {
    if WideLayout.isWide(size) {
      let meter = model.meter.layout(
        bounds: CGRect(origin: .zero, size: size),
        safe: UIEdgeInsets(top: safe.top, left: safe.left, bottom: safe.bottom, right: safe.right))
      let map = WideLayout.plan(
        meter: meter, size: size, safe: safe, side: model.meter.side,
        trayWidth: model.online == nil ? 0 : WideLayout.trayWidth
      ).minimap
      return map.isNull ? nil : map
    }
    return WideLayout.uprightMinimap(size: size, safe: safe, headerBottom: model.headerBottom)
  }

  /// The tray's plates on the screen (TrayView's frames): the coach line keeps out of
  /// any level with it.
  private var trayFrames: [CGRect] {
    let f = TrayView.frames(
      size: bounds.size, safe: insets, meter: meter, side: model.meter.side, online: model.online != nil,
      headerBottom: model.headerBottom)
    return Array(f.plates(open: pitch.openPlate).values)
  }

  /// The meter on the screen: the player's choice where it has its room.
  var meter: MeterLayout { model.meter.layout(bounds: bounds, safe: safeAreaInsets) }
  var insets: ScreenInsets {
    let i = safeAreaInsets
    return ScreenInsets(top: i.top, left: i.left, bottom: i.bottom, right: i.right)
  }

  /// The screen turned (or was resized) under a finger: drawing and hit testing
  /// both follow the new size at once, so a held gesture would map its next move
  /// to another place. Let go of it cleanly instead, sending nothing more.
  private var laidOut = CGSize.zero
  override func layoutSubviews() {
    super.layoutSubviews()
    guard bounds.size != laidOut else { return }
    let first = laidOut == .zero
    laidOut = bounds.size
    if !first {
      cancel()
      pitch.cancelHeld()
      model.refresh()
    }
    setNeedsDisplay()
  }

  #if targetEnvironment(simulator)
    private var lastReviewLayout = ""
    /// The review's layout on a phone on its side, for the review tools: the safe
    /// area iOS gives, the meter, the plan block's place and the minimap, in
    /// points. Written only when it changes.
    private func writeReviewLayout() {
      guard WideLayout.isWide(bounds.size), model.screen == .match else { return }
      let s = insets
      let plan = WideLayout.plan(
        meter: meter, size: bounds.size, safe: s, side: model.meter.side,
        trayWidth: model.online == nil ? 0 : WideLayout.trayWidth)
      func r(_ f: CGRect) -> [Double] {
        f.isNull ? [] : [f.minX, f.minY, f.width, f.height].map { (Double($0) * 10).rounded() / 10 }
      }
      var json: [String: Any] = [
        "size": [Double(bounds.width), Double(bounds.height)],
        "safe": ["top": Double(s.top), "left": Double(s.left), "bottom": Double(s.bottom), "right": Double(s.right)],
        "side": model.meter.side.rawValue, "meter": r(WideLayout.meterBox(meter, size: bounds.size, safe: s, side: model.meter.side)),
        "block": r(plan.block), "edge": plan.edge.rawValue, "reach": r(plan.reach), "minimap": r(plan.minimap),
      ]
      if let c = meter.clock { json["clock"] = [Double(c.center.x), Double(c.center.y), Double(c.radius)] }
      if let floor = pitch.stillFloor {
        // the raise and punishment bar's top and the scene's lowest working point
        json["bar"] = r(WideLayout.bar(height: floor - s.bottom - WideLayout.barLift, size: bounds.size, safe: s))
        json["lowest"] = pitch.stillLowestY(in: bounds.size).map { ($0 * 10).rounded() / 10 }
      }
      guard let data = try? JSONSerialization.data(withJSONObject: json, options: [.sortedKeys]),
        let text = String(data: data, encoding: .utf8), text != lastReviewLayout
      else { return }
      lastReviewLayout = text
      try? data.write(to: URL.temporaryDirectory.appending(path: "review-layout.json"), options: .atomic)
    }
  #endif

  /// The watcher's wide view follows the screen: on while this board watches a match
  /// (the engine frames the whole pitch inside the safe area), off for a player.
  private func syncWide() {
    guard !bounds.isEmpty else { return }
    let was = pitch.wideOn
    do {
      if pitch.watching && model.screen == .match {
        try pitch.watchWide(size: bounds.size, safe: insets)
      } else if pitch.wideOn {
        try pitch.endWide()
      }
    } catch {
      model.error = error.localizedDescription
    }
    // the player's own side's view (engine 1.4.0): off for a watcher and in practice
    pitch.sideView(size: bounds.size, safe: insets)
    // a second finger: the free camera's pinch, or the stance walked by two fingers
    isMultipleTouchEnabled = true
    if !pitch.freeOn { freeTouches = [] }
    if was != pitch.wideOn { DispatchQueue.main.async { [weak self] in self?.model.refresh() } }
  }

  /// The free camera takes the pitch's touches: watching in the wide view, nothing
  /// over the pitch (the hand-off or winner card).
  private var freeWanted: Bool {
    pitch.freeOn && model.screen == .match && pitch.handoff == nil && pitch.need?.winner == nil
  }

  override func draw(_ rect: CGRect) {
    guard let ctx = UIGraphicsGetCurrentContext() else { return }
    syncWide()
    #if targetEnvironment(simulator)
      let start = CACurrentMediaTime()
      defer { if reviewMode == "timing" { timing.draw(start) } }
    #endif
    let backdrop = model.screen == .home || model.screen == .options
    // the screen's scene (GameModel.shownScene): its look, and its effects for
    // the throws it shows, calmed by Reduce Motion
    let look = model.shownScene
    // Black & White is one bit: the backing (at most 2x) is scaled up to a 3x screen
    // pixel for pixel, never blended into greys
    let filter: CALayerContentsFilter = SceneID.shown(look) == "bw" ? .nearest : .linear
    if layer.magnificationFilter != filter { layer.magnificationFilter = filter }
    let reduced = UIAccessibility.isReduceMotionEnabled
    pitch.useLook(look, reduced: reduced)
    let shownCamera = pitch.shownCamera
    let shownScene = pitch.scene
    PitchRenderer.draw(
      in: ctx, size: bounds.size, camera: backdrop ? pitch.camera : shownCamera,
      // behind the options card the pitch is dressed as a match in the chosen scene
      // would be (its ground and set)
      scene: backdrop
        ? (model.screen == .options
          ? pitch.scene.scenery.dressed(look)
          : pitch.scene.scenery)
        : shownScene, look: look,
      effects: backdrop ? nil : pitch.effects, time: pitch.lookTime, reduced: reduced,
      neighbours: backdrop ? nil : model.neighbours.drawn(turned: pitch.scene.neighboursTurned),
      scenery: true)
    #if targetEnvironment(simulator)
      if matchReview == "neighbourstiming" { neighbourTiming.frame(board: self, look: look, reduced: reduced) }
      if reviewMode != nil || matchReview != nil { writeReviewLayout() }
      if let mode = reviewMode, matchReview == nil, reviewReady, !signalled, model.error == nil,
        ReviewOrientation.settled(bounds.size)
      {
        signalled = true
        try? Data(mode.utf8).write(
          to: URL.temporaryDirectory.appending(path: "review-ready"), options: .atomic)
      }
      if let mode = matchReview, !signalled, model.error == nil, ReviewOrientation.settled(bounds.size) {
        let ready =
          switch mode {
          // the match behind home signals its own picture (HomeBackdropView)
          case "home": model.screen == .home && !model.homeMoving
          case "options": model.screen == .options
          case "settings", "matchsettings": model.screen == .settings
          case "practicemenu": model.screen == .practiceMenu
          case "aim", "nudge", "coach", "coachslow": model.screen == .match && pitch.canAim
          // the Hollers board's pictures over the aim (ReviewHoller)
          case "holler", "hollered", "hollermoment", "hollerquiet", "crowdaim", "crowdwatch":
            model.screen == .match && pitch.canAim
          case "drivearc", "drivemeter": reviewReady && pitch.canAim
          case "drivearcopen": reviewReady && pitch.plan
          case "drivecaption": reviewReady && pitch.held == .arc
          case "drivemeterwound": reviewReady && pitch.dial.phase == "winding"
          case "driveflight": reviewReady && pitch.playing
          case "driveverdict", "driveshort": reviewReady && pitch.result != nil
          case "driveshortcoach": reviewReady && pitch.canAim && pitch.coachShort
          case "cpuraise": reviewReady && pitch.raiseWatch == .engine
          case "cpuwatch": reviewReady
          case "cpuraisehand": reviewReady && pitch.need?.kind == "raise"
          case "menu": model.screen == .menu
          case "report", "feedback", "painted": model.screen == .report
          case "verdict": pitch.result != nil
          case "verdictaim": reviewReady && pitch.result != nil && pitch.canAim
          case "plan": pitch.plan
          case "arc": pitch.held == .arc
          case "tilt": pitch.held == .side
          case "stand": pitch.standHeld
          case "raisemany", "raiseauto", "raiserest", "raisedrag", "raiserefused": pitch.need?.kind == "raise"
          case "raisetip": reviewReady && (pitch.need?.kind == "raise" || pitch.raiseShowing)
          case "flight": pitch.playing
          case "handoff": pitch.handoff != nil || pitch.cue != nil
          case "ring": reviewReady && !pitch.ringAges.isEmpty
          case "spin": reviewReady && pitch.spinsFast
          case "raise", "punish": pitch.need?.kind == mode
          case "punishwhy": pitch.need?.kind == "punish" && pitch.placement?.ok == false
          case "computer": reviewReady && pitch.need?.cpu == true
          case "winner": pitch.need?.winner != nil && model.screen == .match
          case "neighbours", "neighbourswide", "neighboursflight": reviewReady && model.neighbours.live
          case "sheet": model.sheet?.done == true && model.screen == .sheet
          default: false
          }
        if ready {
          signalled = true
          try? Data(mode.utf8).write(
            to: URL.temporaryDirectory.appending(path: "review-ready"), options: .atomic)
        }
      }
    #endif
    let hud = PracticeHUD(context: ctx, size: bounds.size)
    if model.screen == .match, pitch.handoff == nil {
      if pitch.need?.aims == true, !pitch.wideOn, !pitch.raiseShowing,
        let map = Self.minimapFrame(model: model, size: bounds.size, safe: insets)
      {
        // WideLayout.plan's place (or the upright one), still while a control is held
        pitch.scene.drawMap(in: ctx, rect: map, look: look)
      }
      // the other kubbs still lying, any of which may be raised next: a dashed outline
      for l in pitch.lyingShapes(in: bounds.size) { hud.pickOutline(l.shape.outline) }
      for e in pitch.raiseEnds(in: bounds.size) { hud.endLabel(e) }
      if pitch.held == .side, !pitch.throwsKubb, let circle = pitch.marker(in: bounds.size) {
        hud.leaningBaton(at: circle, tiltDegrees: Double(pitch.sideStep ?? 0))
      }
    }
    for burst in pitch.bursts {
      if let point = burst.point(size: bounds.size, camera: pitch.shownCamera) {
        hud.burst(burst, at: point)
      }
    }
    // The tap's held display (its arm and words 1.2 s, gone at 1.6 s) stays up while the
    // throw flies, as on the web (Codex on PR 143: the flight starts at the tap, so drawn
    // only under the guard below it vanished at once); never over a watched raise or the
    // hand-off.
    if pitch.playing, model.screen == .practice || model.screen == .match, !pitch.raiseShowing, !pitch.wideOn,
      pitch.handoff == nil, let bar = hudShown()
    {
      let timed = timedDial(linear: true)
      ThrowHud.draw(ctx, bar.g, timed.dial, alpha: bar.alpha, mono: skin.mono)
      hud.hudWords(
        bar.g, timed.dial, lines: [timed.prompt, MeterWords.distance(pitch.distance)].compactMap { $0 },
        width: bounds.width, alpha: bar.alpha)
    }
    // the meter, its nudge and the coach: never over a watched raise
    if model.screen == .practice || model.screen == .match, !pitch.playing, !pitch.raiseShowing, !pitch.wideOn,
      pitch.handoff == nil, pitch.need == nil || pitch.need?.aims == true
    {
      // One display for every throw (the web's 1.26.0): the player's own on the heads-up
      // display, the computer's or another player's swing on the same marks at the bar's
      // home, faded, with WATCH in the thrower's team colour and no distance. No coach
      // line (the king-in-the-line lead is MatchCards'); the idle hint is a ghost of the
      // one throw, beside the summon spot; the web's game.js since PR 240 at bd93041.
      let timed = timedDial(linear: true)
      let watching = model.screen == .match && pitch.need?.aims == true && !pitch.canAim
      let distance = watching ? nil : MeterWords.distance(pitch.distance)
      if watching {
        let team = pitch.need?.side == "B"
        let bar = ThrowHud.home(size: bounds.size, safe: insets)
        let d = pitch.dial
        ThrowHud.draw(ctx, bar, d, alpha: ThrowHud.tune.watchAlpha, mono: skin.mono)
        hud.hudWords(
          bar, d, lines: [ThrowHud.watchWords], width: bounds.width, alpha: ThrowHud.tune.watchAlpha,
          fill: skin.mono ? .white : UIColor(team ? skin.teamB : skin.teamA))
      } else if let bar = hudShown() {
        // the throw as a heads-up display, summoned where the pull started (ThrowHud.swift)
        let d = timed.dial
        ThrowHud.draw(ctx, bar.g, d, alpha: bar.alpha, mono: skin.mono)
        hud.hudWords(
          bar.g, d, lines: [timed.prompt, distance].compactMap { $0 }, width: bounds.width, alpha: bar.alpha)
      } else {
        if let t = ghostTime {
          // the idle hint: a ghost of the one throw beside the summon spot, gone at the next
          // press (ThrowGhost.swift; under Reduce Motion one still picture)
          let d = pitch.dial
          let spot = CGPoint(x: bounds.width * 0.72, y: bounds.height * 0.55)
          let bar = ThrowHud.summon(at: spot, size: bounds.size, safe: insets)
          let f = ThrowHud.ghostAt(t, d, reduced: ghostReduced)
          let alpha = reviewGhost ? 1 : CGFloat(nudgeShow.alpha)
          ThrowHud.drawGhost(ctx, bar, d, f, alpha: alpha, mono: skin.mono)
          hud.hudWords(
            bar, ThrowHud.ghostDial(d, f), lines: [f.step.words].compactMap { $0 }, width: bounds.width,
            alpha: alpha * CGFloat(f.alpha) * ThrowHud.ghostTune.alpha)
        }
        // aiming with nothing held: light words at the foot (the web's drawSummonHint)
        let since = timedLast.map { CACurrentMediaTime() - $0.at } ?? .infinity
        let words =
          since < ThrowHud.tune.words
          ? timedLast?.words : nudge.thrown < ThrowHud.tune.hintThrows ? ThrowHud.summonWords : nil
        let text = [words, distance].compactMap { $0 }.joined(separator: " · ")
        hud.hudWords(
          text,
          at: CGPoint(
            x: bounds.width - safeAreaInsets.right - ThrowHud.tune.footIn,
            y: bounds.height - safeAreaInsets.bottom - ThrowHud.tune.footLift),
          right: true, alpha: words == nil ? 0.85 : 1)
      }
    }
  }

  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
    // the timed throw's swing is sweeping: a press anywhere is the tap, before anything else
    if let s = swing, let t = touches.first {
      swing = nil
      tap(s, at: t.timestamp)
      return
    }
    if freeWanted {
      for t in touches where freeTouches.count < 2 { freeTouches.append((t, t.location(in: self))) }
      return
    }
    // a second finger while the first is on the pitch: the first press is let go of (a
    // pull not let go throws nothing) and the two walk the stance (the web's twoFingers)
    if let first = tracking, let second = touches.first(where: { $0 !== first }), twoFingers(first, second) {
      return
    }
    if pitch.raiseShowing {
      // a tap during a watched raise: the rest of it at once (AutoRaise.swift)
      // online, through the pitch: the actions waiting behind it go on at once
      run { if let online = model.online { try online.skipRaise() } else { try pitch.skipRaise() } }
      wake()
      return
    }
    guard pitch.acceptsInput, !pitch.playing, tracking == nil, let t = touches.first else { return }
    // the player starts to aim: the last verdict goes (it never stands in the way)
    if pitch.canAim, pitch.result != nil {
      pitch.verdictAway()
      model.refresh()
    }
    if pitch.openPlate != nil {
      // a tap outside the open plate closes it, and does nothing else
      run { try pitch.tapPlate(nil) }
      return
    }
    let p = t.location(in: self)
    startPoint = p
    startTime = t.timestamp
    moved = false
    ringPull = false
    stepNudge()
    nudge.input()
    if pitch.need?.kind == "raise" {
      gesture = .raise
      // a press on another lying kubb picks it (any order, engine 1.4.0); then, as on the
      // picked one, a drag tips it up
      pickedOnPress = false
      if let picked = try? pitch.pickLying(at: p, size: bounds.size) {
        pickedOnPress = true
        raiseShape = picked
        setNeedsDisplay()
      } else {
        let g = pitch.raiseGeometry(in: bounds.size)
        raiseShape = RaiseTouch.on(g, p) ? g : nil
      }
    } else if pitch.need?.kind == "punish" {
      gesture = .punishment
      run { try pitch.movePunishment(to: p, size: bounds.size) }
    } else if !pitch.canAim {
      return
    } else {
      // The thrower's mark drags the stance and the target's ring aims; any other press
      // on the pitch waits (the owner, 2026-12-04: "when you start pulling down, then it
      // just kind of automatically starts doing that"): a pull down is the timed throw,
      // the heads-up display summoned over the press; a tap or another drag aims.
      let size = bounds.size
      switch meter.start(
        p, in: size, ring: pitch.targetRing(in: size), stance: pitch.stancePoint(in: size),
        aimable: pitch.tapCouldAim(p, size: size))
      {
      case .stance:
        gesture = .stance
      case .aim where pitch.targetRing(in: size)?.contains(p) == true:
        // A tap puts the circle there; a drag anywhere moves it from where it is (AimDrag);
        // a pull mostly down from it is the throw (PressMove, the owner 2026-12-05).
        gesture = .aim
        ringPull = true
        lastAimPoint = p
      case .meter, .aim:
        gesture = .summon
        lastAimPoint = p
      }
    }
    tracking = t
    // both fingers landed in one event (Codex on PR 143): the pair walks the stance at
    // once, as when the second comes later
    if let second = touches.first(where: { $0 !== t }) { twoFingers(t, second) }
  }
  /// The fingers on the free camera moved: one turns round the pitch and raises or
  /// lowers the eye; two pinch closer or farther, twist to turn, and slide the ground.
  private func moveFree(_ touches: Set<UITouch>) {
    guard freeWanted else {
      freeTouches = []
      return
    }
    for i in freeTouches.indices where touches.contains(freeTouches[i].touch) {
      let from = freeTouches[i].at, to = freeTouches[i].touch.location(in: self)
      if freeTouches.count == 1 {
        pitch.moveFree { $0.oneFinger(dx: Double(to.x - from.x), dy: Double(to.y - from.y)) }
      } else {
        let other = freeTouches[1 - i].at
        pitch.moveFree { $0.twoFingers(from: from, to: to, other: other) }
      }
      freeTouches[i].at = to
    }
    model.refresh()
    setNeedsDisplay()
  }

  /// A pull down from the press at `p` (landed at `time`) begins the timed throw: a meter
  /// contact held from the press until the tap, and the heads-up display summoned there.
  @discardableResult private func beginPull(at p: CGPoint, time: TimeInterval) -> Bool {
    guard let contact = pitch.beginMeterInput() else { return false }
    // the pull's scale follows the room under the press (the web's pullUnit)
    let unit = TimedThrow.pullUnit(y: Double(p.y), size: bounds.size)
    pull = (TimedThrow(y: Double(p.y), time: time, unit: unit), contact)
    gesture = .pull
    timedLast = nil
    hudBar = ThrowHud.summon(at: p, size: bounds.size, safe: insets)
    nudge.meterPressed()
    wake()
    return true
  }

  /// May two fingers walk the stance now? (The web's standWanted.)
  private var standWanted: Bool {
    pitch.canAim && pitch.acceptsInput && !pitch.playing && pitch.openPlate == nil && pitch.need?.kind != "raise"
      && pitch.need?.kind != "punish" && !freeWanted
  }

  /// A second finger down while `first` is on the pitch: the first press is let go of and
  /// the two walk the stance. False where the first press is something else (a drag of
  /// the stance, a raise) or STAND is not wanted.
  @discardableResult private func twoFingers(_ first: UITouch, _ second: UITouch) -> Bool {
    guard standWanted, [.summon, .pull, .aim].contains(gesture) else { return false }
    if gesture == .aim, moved { run { try pitch.settleAim() } }
    dropTimed()
    hudBar = nil
    timedLast = nil
    gesture = .two
    twoAt = [
      ObjectIdentifier(first): first.location(in: self), ObjectIdentifier(second): second.location(in: self),
    ]
    nudge.input()
    wake()
    return true
  }

  /// The two fingers moved: the middle of the two moves by half of one finger's move,
  /// the view's width the whole line, its height the ground from the farthest back to
  /// the farthest forward, up stepping forward (the web's twoMove and standBy).
  private func twoMove(_ touches: Set<UITouch>) {
    for t in touches {
      let id = ObjectIdentifier(t)
      guard let last = twoAt[id] else { continue }
      let p = t.location(in: self)
      twoAt[id] = p
      let dx = (p.x - last.x) / 2, dy = (p.y - last.y) / 2
      guard dx != 0 || dy != 0, standWanted else { continue }
      let span = pitch.standSpan
      run {
        try pitch.standStep(
          dx: Double(dx / max(1, bounds.width)) * (span.x1 - span.x0),
          dy: Double(-dy / max(1, bounds.height)) * (span.yFront - span.yBack))
      }
    }
  }

  /// The pull follows the finger: every coalesced sample, then the touch itself.
  private func trackPull(_ t: UITouch, event: UIEvent?) {
    guard var p = pull else { return }
    for c in event?.coalescedTouches(for: t) ?? [] { p.stroke.track(y: Double(c.location(in: self).y)) }
    p.stroke.track(y: Double(t.location(in: self).y))
    pull = p
  }

  /// Letting go of the pull: the swing starts and waits for the tap, or a short pull is
  /// let down, throwing nothing.
  private func letGo(_ t: UITouch, event: UIEvent?) {
    trackPull(t, event: event)
    guard var p = pull else { return }
    pull = nil
    if p.stroke.start(at: t.timestamp) {
      swing = p
    } else {
      timedLast = (TimedThrow.words(.pull, offMs: nil), p.stroke.back, nil, CACurrentMediaTime())
      if pitch.isMeterContact(p.contact) { run { try pitch.cancelInput() } }
      nudge.pressEnded(thrown: false)
    }
    wake()
  }

  /// The tap on the sweeping swing, judged on the touch's own time: on the swing it throws
  /// at the arm the sweep had reached, too early or too late it lets the throw down.
  private func tap(_ s: (stroke: TimedThrow, contact: UInt64), at time: TimeInterval) {
    let r = s.stroke.release(at: time)
    var off: Double?
    var stop: Double?
    if case .thrown(_, let at) = r {
      stop = at
      off = s.stroke.offMs(stop: at, releaseLo: pitch.dial.releaseLo, releaseHi: pitch.dial.releaseHi)
    }
    timedLast = (TimedThrow.words(r, offMs: off), s.stroke.back, stop, CACurrentMediaTime())
    guard case .thrown(let back, let at) = r, pitch.acceptsInput, !pitch.playing,
      pitch.isMeterContact(s.contact)
    else {
      if pitch.isMeterContact(s.contact) { run { try pitch.cancelInput() } }
      nudge.pressEnded(thrown: false)
      wake()
      return
    }
    run {
      let thrown =
        try model.online?.applyTimedThrow(back: back, stop: at, contact: s.contact)
        ?? pitch.applyTimedThrow(back: back, stop: at, contact: s.contact)
      nudge.pressEnded(thrown: thrown)
      if thrown { UserDefaults.standard.set(nudge.thrown, forKey: "pitch.throwsMade") }
    }
    meterChanged = true
    wake()
  }

  /// Where the ghost is in its loop while the idle hint shows (or a review freezes it).
  private var ghostTime: Double? {
    if reviewGhost { return reviewNudgeAt }
    return nudgeShow.show && nudgeShow.alpha > 0 ? nudgeShow.t : nil
  }
  private var ghostReduced: Bool {
    #if targetEnvironment(simulator)
      if reviewGhost, ProcessInfo.processInfo.environment["NUDGE_STILL"] != nil { return true }
    #endif
    return UIAccessibility.isReduceMotionEnabled
  }
  private var reviewGhost: Bool { reviewNudgeAt != nil }
  private var reviewNudgeAt: Double? {
    #if targetEnvironment(simulator)
      return reviewNudge
    #else
      return nil
    #endif
  }

  /// The heads-up display's bar and its alpha: while the pull or swing is live (or a review
  /// still holds the finger down), and while the tap's arm is held and fading.
  private func hudShown() -> (g: LinearMeter, alpha: CGFloat)? {
    if pull != nil || swing != nil, let hudBar { return (hudBar, 1) }
    #if targetEnvironment(simulator)
      if reviewHeld {
        let home = CGPoint(x: bounds.width * 0.8, y: bounds.height * 0.62)
        return (hudBar ?? ThrowHud.summon(at: home, size: bounds.size, safe: insets), 1)
      }
    #endif
    guard let hudBar, let last = timedLast, last.stop != nil else { return nil }
    let alpha = ThrowHud.fade(since: CACurrentMediaTime() - last.at)
    return alpha > 0 ? (hudBar, alpha) : nil
  }

  /// The dial and prompt the meter draws: from the pull or swing while one is live, the
  /// last tap's arm and words a moment after it, else the engine's (the web's timedDial).
  private func timedDial(linear: Bool) -> (dial: DialState, prompt: String?) {
    let now = CACurrentMediaTime()
    let dial = pitch.dial
    if let s = pull?.stroke ?? swing?.stroke {
      let d = dial.timed(s, arm: s.arm(at: now))
      return (d, d.prompt)
    }
    let since = timedLast.map { now - $0.at } ?? .infinity
    var shown = dial
    if let last = timedLast, let stop = last.stop, since < 1.2 {
      shown = dial.drawn(phase: "swinging", arm: stop, back: last.back, prompt: dial.prompt)
    }
    if let words = timedLast?.words, since < 3 { return (shown, words) }
    return (shown, timedWords(dial.prompt, linear: linear))
  }

  override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
    if !freeTouches.isEmpty {
      moveFree(touches)
      return
    }
    guard pitch.acceptsInput else {
      cancel()
      return
    }
    if gesture == .two {
      twoMove(touches)
      return
    }
    guard let t = tracking, touches.contains(t) else { return }
    if gesture == .pull {
      trackPull(t, event: event)
      return
    }
    let p = t.location(in: self)
    if gesture == .summon || (gesture == .aim && ringPull) {
      // past the slop: mostly downward is the pull, from the press and its time; any
      // other drag moves the aim, as a drag on the pitch does (the web's summon). From
      // the ring, the other drag is the ring's own (the web's ringPull).
      let way = PressMove.of(dx: p.x - startPoint.x, dy: p.y - startPoint.y)
      if way == .undecided { return }
      let fromRing = gesture == .aim
      ringPull = false
      if way == .pull, pitch.canAim, beginPull(at: startPoint, time: startTime) {
        moved = true
        trackPull(t, event: event)
        return
      }
      if !fromRing {
        gesture = .aim
        moved = true
        lastAimPoint = p
        return
      }
    }
    let slop = gesture == .aim ? AimDrag.slop : MeterLayout.tapSlop
    let crossed = !moved && hypot(p.x - startPoint.x, p.y - startPoint.y) > slop
    moved = moved || crossed
    switch gesture {
    case .aim:
      // The slop is not travel: the circle starts moving from where the drag became one.
      if crossed { lastAimPoint = p }
      guard moved, p != lastAimPoint else { break }
      let d = CGVector(dx: p.x - lastAimPoint.x, dy: p.y - lastAimPoint.y)
      lastAimPoint = p
      run { try pitch.nudgeAim(by: d) }
    case .stance: run { try pitch.stance(at: p, size: bounds.size) }
    case .punishment: run { try pitch.movePunishment(to: p, size: bounds.size) }
    case .raise where moved:
      if let g = raiseShape { run { try pitch.raiseDrag(g, from: startPoint, to: p) } }
    case .pull, .summon, .two, .raise, nil: break
    }
  }
  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
    if !freeTouches.isEmpty {
      freeTouches.removeAll { touches.contains($0.touch) }
      return
    }
    guard pitch.acceptsInput else {
      cancel()
      return
    }
    if gesture == .two {
      // either finger lifted ends the stance's walk
      if touches.contains(where: { twoAt[ObjectIdentifier($0)] != nil }) {
        twoAt = [:]
        tracking = nil
        gesture = nil
      }
      return
    }
    guard let t = tracking, touches.contains(t) else { return }
    // the finger was down until now: a sleeping link saw none of it, and the
    // step after the lift would count the whole press as time stuck
    stepNudge()
    switch gesture {
    case .pull:
      letGo(t, event: event)
    case .summon:
      // a tap: the aim, there
      run { try pitch.tapAim(at: t.location(in: self), size: bounds.size) }
    case .aim:
      if moved {
        run { try pitch.settleAim() }
      } else {
        run { try pitch.tapAim(at: t.location(in: self), size: bounds.size) }
      }
    case .raise:
      // a tap: the end it means; a drag: past half way it stands, short of that nothing
      if !moved {
        let p = t.location(in: self)
        if !pickedOnPress, let i = pitch.raisePick(at: p, size: bounds.size) { run { try pitch.raiseTap(i) } }
      } else {
        run { try pitch.raiseLetGo() }
      }
      raiseShape = nil
      wake()
    case .stance, .punishment, .two, nil: break
    }
    tracking = nil
    gesture = nil
  }
  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
    if !freeTouches.isEmpty {
      freeTouches.removeAll { touches.contains($0.touch) }
      return
    }
    if gesture == .two {
      if touches.contains(where: { twoAt[ObjectIdentifier($0)] != nil }) { cancel() }
      return
    }
    guard let t = tracking, touches.contains(t) else { return }
    stepNudge()
    cancel()
    wake()
  }

  #if targetEnvironment(simulator)
    /// Review stills use the actual pitch, dial input, clock and drawing layers.
    private func prepareReview(_ mode: String) throws {
      guard ["aim", "flight", "rest", "timing", "wind", "beside", "marks", "nudge"].contains(mode) else { return }
      let dt = 1.0 / 60
      // Snap the circle one kubb to the right of its initial target (REVIEW_DEFAULT_AIM: the
      // aim the engine offers, swung as it is: the king warning's pictures)
      if ProcessInfo.processInfo.environment["REVIEW_DEFAULT_AIM"] == nil, let m = pitch.marker(in: bounds.size) {
        try pitch.target(
          CGPoint(x: m.x + bounds.width * 0.22, y: m.y), size: bounds.size, snap: true)
      }
      if mode == "aim" { return }
      if mode == "nudge" {
        // the nudge frozen at NUDGE_AT s into its loop (NUDGE_STILL: reduced motion)
        reviewNudge = Double(ProcessInfo.processInfo.environment["NUDGE_AT"] ?? "") ?? 1.0
        return
      }
      let back = ((pitch.dial.powerHi ?? 100) + (pitch.dial.powerLo ?? 80)) / 2
      let stop = ((pitch.dial.releaseHi ?? 48) + (pitch.dial.releaseLo ?? 32)) / 2
      func arm(_ angle: Double) throws {
        let a = angle * .pi / 180
        pitch.sample(CGPoint(x: sin(a), y: cos(a)))
        try pitch.tick(dt)
      }
      try arm(0)
      var a = -5.0
      try arm(a)
      while a > -back {
        a = max(-back, a - 400 * dt)
        try arm(a)
      }
      if mode == "wind" || mode == "beside" {
        // Held at the back of the swing: the meter mid-throw, the finger still down
        // (beside: the same since the clock's spoke went with its drag).
        reviewHeld = true
        return
      }
      while a < stop {
        a = min(stop, a + 2400 * dt)
        try arm(a)
      }
      pitch.sample(nil)
      try pitch.tick(dt)
      guard pitch.playing else { throw ReviewError.noRelease }
      if mode == "timing" { return }
      if mode == "flight" {
        for _ in 0..<22 { try pitch.tick(dt) }
      } else {
        for _ in 0..<2000 where pitch.result == nil { try pitch.tick(dt) }
        guard pitch.result != nil else { throw ReviewError.noRest }
        // The next aim, with the last throw's marks on the meter.
        if mode == "marks" { for _ in 0..<2000 where pitch.playing { try pitch.tick(dt) } }
      }
    }
    private enum ReviewError: Error { case noRelease, noRest }

    /// A swing on the dial as a player makes it: back to `back` (nil: the power band's
    /// middle), a fast flick to the release band's middle, the finger lifted.
    private func reviewSwing(back: Double?) throws {
      let dt = 1.0 / 60
      let back = back ?? ((pitch.dial.powerHi ?? 100) + (pitch.dial.powerLo ?? 80)) / 2
      let stop = ((pitch.dial.releaseHi ?? 48) + (pitch.dial.releaseLo ?? 32)) / 2
      func arm(_ angle: Double) throws {
        let a = angle * .pi / 180
        pitch.sample(CGPoint(x: sin(a), y: cos(a)))
        try pitch.tick(dt)
      }
      try arm(0)
      var a = -5.0
      try arm(a)
      while a > -back {
        a = max(-back, a - 400 * dt)
        try arm(a)
      }
      while a < stop {
        a = min(stop, a + 2400 * dt)
        try arm(a)
      }
      pitch.sample(nil)
      try pitch.tick(dt)
    }

    /// Engine 0.16's drive (the advantage fixture): the thrower DRIVE_AT m short of the
    /// nearest field kubb (8: a far base kubb), ARC at its floor with DRIVE_FLOOR=1, then
    /// the shot's own step: the ARC plate open (the side view), a finger on its drive part
    /// (the caption), the meter wound to the band, a drive in flight (FLIGHT_FRAMES in),
    /// at rest with its verdict, one short of the band (SHORT) and the aim after it (the
    /// coach's lead).
    private func prepareDrive(_ mode: String) throws {
      let env = ProcessInfo.processInfo.environment
      let dt = 1.0 / 60
      try pitch.reviewStand(short: Double(env["DRIVE_AT"] ?? "") ?? 1.5)
      if env["DRIVE_FLOOR"] == "1" {
        pitch.slide(.arc, to: 0, phase: .up)
        for _ in 0..<90 { try pitch.tick(dt) }
      }
      switch mode {
      case "drivearcopen":
        try pitch.tapPlate(.arc)
        for _ in 0..<90 { try pitch.tick(dt) }
      case "drivecaption":
        try pitch.tapPlate(.arc)
        pitch.slide(.arc, to: pitch.driveFraction * 0.4, phase: .down)
        for _ in 0..<90 { try pitch.tick(dt) }
      case "drivemeterwound":
        let back = ((pitch.dial.powerHi ?? 100) + (pitch.dial.powerLo ?? 80)) / 2
        var a = 0.0
        while a > -back {
          a = max(-back, a - 400 * dt)
          let r = a * .pi / 180
          pitch.sample(CGPoint(x: sin(r), y: cos(r)))
          try pitch.tick(dt)
        }
        reviewHeld = true
      case "driveflight":
        try reviewSwing(back: nil)
        let n = Int(env["FLIGHT_FRAMES"] ?? "") ?? 8
        for _ in 0..<n where pitch.playing { try pitch.tick(dt) }
      case "driveverdict", "driveshort", "driveshortcoach":
        try reviewSwing(back: mode == "driveverdict" ? nil : (pitch.dial.powerLo ?? 100) - 30)
        for _ in 0..<2000 where pitch.result == nil { try pitch.tick(dt) }
        if mode == "driveshortcoach" {
          for _ in 0..<2000 where !pitch.canAim { try pitch.tick(dt) }
          pitch.verdictAway()
        }
      default: break
      }
    }
  #endif
}
