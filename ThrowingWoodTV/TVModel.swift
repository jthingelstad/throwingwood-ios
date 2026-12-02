import AVFAudio
import KubbPitch
import KubbRenderer
import Observation
import SwiftUI

/// The Apple TV app's state (docs/TVOS.md): a watch-only client of one shared pitch. The
/// TV never throws. It either makes a pitch for the room (a player of the pitch with no
/// side, so the pitch makes it host and the people on their phones play), or watches an
/// open game as an observer. Everything about the pitch is the kit's `OnlinePitch`, as on
/// the iPhone and the headset.
@MainActor @Observable final class TVModel {
  enum Screen: Equatable { case start, games, pitch }
  enum GamesState: Equatable { case looking, shown, failed }

  static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
  /// A Debug build's UI test reads the board's last action and hash (`pitch-probe`).
  static let probing = ProcessInfo.processInfo.environment["TV_PITCH_PROBE"] == "1"
  /// A Debug build may replay any throw that knocks something down, for the review pictures.
  static let replayAny: Bool = {
    #if DEBUG
      ProcessInfo.processInfo.environment["TV_REPLAY_ANY"] == "1"
    #else
      false
    #endif
  }()

  var screen = Screen.start
  private(set) var online: OnlinePitch?
  /// This TV made the pitch (it is the pitch's first player, so its host while it is on).
  private(set) var made = false
  private(set) var connecting = false
  var notice = ""
  /// The engine's wide view instead of the thrower's (the remote's Play/Pause).
  var wide = false

  private(set) var games: [OpenGame] = []
  private(set) var gamesNow = 0
  private(set) var gamesState = GamesState.looking
  @ObservationIgnored private var gamesTask: Task<Void, Never>?

  /// What the broadcast shows over the pitch, read from the board after each frame.
  private(set) var show = Broadcast()
  private(set) var replay: ShotReplay?
  @ObservationIgnored let recorder = ShotRecorder()
  private(set) var probe = ""

  @ObservationIgnored private var request: Task<Void, Never>?
  @ObservationIgnored private let updates = UpdateCheck(url: PitchEndpoints.versions, app: version)
  @ObservationIgnored private var audio: PitchAudio?
  @ObservationIgnored private var active = false
  @ObservationIgnored private var namesBoard: PitchSession?
  @ObservationIgnored private var handoffShown: (text: String, until: Double)?

  // MARK: - Entering and leaving a pitch

  /// "Start a pitch for this TV": a fresh code, made by joining it as a player (`create`).
  func host() { enter(.fresh(), create: true) }

  /// "Watch": an open game, or a code, as an observer.
  func watch(_ input: String) {
    guard let link = PitchLink(Self.typed(input)) else {
      notice = "Enter a Throwing Wood pitch code or link."
      return
    }
    enter(link.observing(true), create: false)
  }

  /// A code as someone types what a screen shows: in fours ("k7mp q2rs twxy", as the TV
  /// shows it) or the address without its scheme ("throwingwood.com/p/<code>", as the TV
  /// and the web show it). A full link is left to `PitchLink`.
  static func typed(_ input: String) -> String {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.contains("://") else { return text }
    for host in ["throwingwood.com/p/", "www.throwingwood.com/p/"] where text.lowercased().hasPrefix(host) {
      return "https://throwingwood.com/p/" + text.dropFirst(host.count).filter { !$0.isWhitespace }
    }
    return text.filter { !$0.isWhitespace }
  }

  private func enter(_ link: PitchLink, create: Bool) {
    request?.cancel()
    stopGames()
    let previous = online
    online = nil
    made = create
    wide = false
    replay = nil
    recorder.clear()
    notice = ""
    connecting = true
    screen = .pitch
    syncIdle()
    request = Task {
      await previous?.leave()
      await updates.ask()
      guard !Task.isCancelled else { return }
      defer { connecting = false }
      guard !updates.state.blocksOnline else {
        notice = "Update Throwing Wood to play online."
        screen = .start
        syncIdle()
        return
      }
      do {
        let game = try OnlinePitch(
          url: PitchEndpoints.server, link: link, create: create, name: try deviceName(),
          appVersion: Self.version, api: PitchAPI(base: PitchEndpoints.api, appVersion: Self.version),
          identities: KeychainPitchIdentities.shared, reveals: KeychainPitchReveals.shared)
        attachSound(game.board)
        online = game
        if active { game.connect() }
      } catch {
        notice = error.localizedDescription
        screen = .start
        syncIdle()
      }
    }
  }

  /// The TV's own generated name (PlayerName): what the lobby lists it as.
  private func deviceName() throws -> String {
    if namesBoard == nil { namesBoard = try PitchSession(appVersion: Self.version) }
    return PlayerName.load(.standard, names: namesBoard!.names)
  }

  /// Back to the start screen, off the pitch for good (`leave`: a host passes the pitch on).
  func leave() {
    request?.cancel()
    let game = online
    online = nil
    replay = nil
    recorder.clear()
    connecting = false
    screen = .start
    show = Broadcast()
    syncIdle()
    audio?.silence()
    Task { await game?.leave() }
  }

  // MARK: - The host's lobby (this TV made the pitch)

  func startMatch() {
    guard let game = online, game.isHost, game.canStart else { return }
    Task {
      do {
        _ = try await game.start(seed: Int.random(in: 1...0x7fffffff), at: MatchClock.start().json)
      } catch { game.note = "Could not start the match." }
    }
  }

  /// A side's scene for the next match (the lobby's Scene row, the engine's choices).
  func pick(_ key: String, _ value: String) {
    guard let game = online, game.isHost else { return }
    Task { try? await game.option(key, value) }
  }

  /// The host's computer seats (the iPhone host's ADD COMPUTER, level, TO A / TO B and
  /// REMOVE): the same lobby writes, through `OnlinePitch`, the engine's reducers deciding
  /// every rule (six a team, people and computers together).
  func addComputer(_ side: String) { seat { try await $0.addComputer(side) } }
  func seatLevel(_ seat: LobbySeat, _ level: String) { self.seat { try await $0.seatLevel(seat.id, level) } }
  func moveSeat(_ seat: LobbySeat, to side: String) { self.seat { try await $0.moveSeat(seat, .across(side)) } }
  func removeSeat(_ seat: LobbySeat) { self.seat { try await $0.removeSeat(seat) } }
  private func seat(_ change: @escaping (OnlinePitch) async throws -> Void) {
    guard let game = online, game.isHost, !game.observing else { return }
    Task {
      do { try await change(game) } catch { game.note = "Could not change the computer players." }
    }
  }

  /// The winner card's PLAY AGAIN HERE: the pitch back to its lobby with the same people.
  func playAgain() {
    guard let game = online, game.isHost else { return }
    replay = nil
    recorder.clear()
    Task {
      do { try await game.rematch() } catch { game.note = "Could not go back to the lobby." }
    }
  }

  // MARK: - The open games list

  func openGames() {
    screen = .games
    notice = ""
    gamesTask?.cancel()
    gamesState = games.isEmpty ? .looking : .shown
    gamesTask = Task {
      while !Task.isCancelled {
        do {
          let list = try await PitchAPI.openGames(server: PitchEndpoints.server, appVersion: Self.version)
          games = list.games
          gamesNow = list.now
          gamesState = .shown
        } catch {
          if !Task.isCancelled { gamesState = .failed }
        }
        try? await Task.sleep(for: OpenGames.every)
      }
    }
  }

  func stopGames() {
    gamesTask?.cancel()
    gamesTask = nil
  }

  func backToStart() {
    stopGames()
    screen = .start
  }

  // MARK: - The app and the TV

  /// The scene phase: the pitch goes with the background (the Apple TV sleeps) and comes
  /// back as the same member, the same watcher, on return.
  func phase(_ phase: ScenePhase) {
    active = phase == .active
    if phase == .background {
      online?.background()
      audio?.suspend()
    }
    if phase == .active {
      prepareSound()
      online?.connect()
      online?.pitch.retryNow()
    }
    syncIdle()
  }

  /// The screen never dims or sleeps while a pitch is shown: a match is watched, not
  /// touched.
  private func syncIdle() {
    UIApplication.shared.isIdleTimerDisabled = screen == .pitch && active
  }

  private func prepareSound() {
    let session = AVAudioSession.sharedInstance()
    do {
      if session.category != .ambient { try session.setCategory(.ambient) }
      try session.setActive(true)
      if audio == nil { audio = try PitchAudio() }
      try audio?.start()
    } catch {
      // the match is still watched without sound
    }
  }

  private func attachSound(_ board: PitchSession) {
    board.onFeedback = { [weak self, weak board] cue in
      guard let self, active, replay == nil, let s = cue.sound else { return }
      audio?.play(s, scene: board?.scene.look, calm: UIAccessibility.isReduceMotionEnabled)
    }
    board.cancelFeedback = { [weak self] in self?.audio?.silence() }
  }

  // MARK: - Each frame

  /// One frame of the match: the pitch and its board move on, the throw shown is kept for
  /// a replay, and a notable one is played again once it has come to rest. A new throw
  /// always wins over a replay. True when the picture changed.
  func frame(_ dt: Double, size: CGSize) -> Bool {
    guard let game = online else { return false }
    let board = game.board
    syncView(board, size: size)
    recorder.before(board)
    var drew = false
    do { drew = try game.tick(dt) } catch { game.note = error.localizedDescription }
    recorder.after(board, dt: dt)
    let reduced = UIAccessibility.isReduceMotionEnabled
    if replay == nil, !board.playing, game.stage == .match {
      if !reduced, let r = Self.replayAny ? recorder.takeAny() : recorder.takeReplay() {
        r.onFeedback = { [weak self, weak board] cue in
          guard let self, active, let s = cue.sound else { return }
          audio?.play(s, scene: board?.scene.look, calm: UIAccessibility.isReduceMotionEnabled)
        }
        replay = r
      }
    }
    if let r = replay {
      if board.playing || game.stage != .match || !r.tick(dt) { replay = nil }
      drew = true
    }
    let next = Broadcast(game: game, replay: replay, made: made, handoff: handoffLine(game))
    if next != show {
      show = next
    }
    if Self.probing {
      let text = "\(game.displayedSeqForProbe) \(game.displayedHash)"
      if text != probe { probe = text }
    }
    return drew
  }

  /// Someone's turn starting (the banner the pitch gives a watcher), held on screen as a
  /// lower third for `HandoffBanner.ms`.
  private func handoffLine(_ game: OnlinePitch) -> String? {
    let now = Date().timeIntervalSince1970
    if let banner = game.watchHandoff {
      handoffShown = (TVWords.handoff(banner.handoff), now + Double(HandoffBanner.ms) / 1000)
    } else if let card = game.board.handoff {
      // a card the seat did not turn into a banner: shown and put away, never waited on
      handoffShown = (TVWords.handoff(card), now + Double(HandoffBanner.ms) / 1000)
      game.board.dismissHandoff()
    }
    guard let shown = handoffShown, now < shown.until else {
      handoffShown = nil
      return nil
    }
    return shown.text
  }

  /// The thrower's view, or the engine's wide view of the whole pitch.
  private func syncView(_ board: PitchSession, size: CGSize) {
    guard size.width > 0, !board.playing else { return }
    if wide {
      _ = try? board.watchWide(size: size, safe: ScreenInsets(top: 60, left: 80, bottom: 60, right: 80))
    } else if board.wideOn {
      try? board.endWide()
    }
  }
}

/// What the broadcast shows over the pitch, as one value so the overlay changes only when
/// it does.
struct Broadcast: Equatable {
  var stage = ""
  var teams = ["A": "Team A", "B": "Team B"]
  var standing: [String: Int] = [:]
  var throwing: String?
  var thrower: String?
  var line = ""
  var flag: String?
  var handoff: String?
  var replay: String?
  var slow = false
  var winner: String?
  var winnerSide: String?
  var winnerLine: String?
  var look = "day"
  /// WAIT on the out-of-step card: the match shown on its last good state, and it says so
  /// for as long as it is shown (TrustWords.status, docs/ONLINE.md).
  var stale: String?

  init() {}

  @MainActor init(game: OnlinePitch, replay: ShotReplay?, made: Bool, handoff: String?) {
    let board = game.board
    look = SceneID.shown(board.scene.look)
    guard game.stage == .match, let need = board.need else { return }
    stage = "match"
    if game.outOfStepWaiting { stale = TrustWords.status }
    if let t = need.teams { teams = t }
    standing = need.standing ?? [:]
    throwing = need.side
    thrower = need.setup?.thrower?.name ?? need.team
    line = HeaderWords.line(
      turn: need.turn ?? 1, n: need.setup?.n, of: need.setup?.of, projectile: need.setup?.projectile,
      watching: false, thrower: need.setup?.thrower)
    if let r = board.result, !board.inFlight { flag = r.headline }
    self.handoff = handoff
    self.replay = replay.map { $0.headline ?? "Replay" }
    // a replay has the screen to itself: the live turn's words come back after it
    if replay != nil {
      thrower = nil
      self.handoff = nil
      flag = nil
    }
    slow = board.slow && board.playing
    // the winner card waits for the winning throw's replay to end
    if let w = need.winner, replay == nil {
      winner = w.winnerName
      winnerSide = w.winner
      winnerLine = need.how ?? TVWords.turns(w.turns)
      flag = nil
      self.handoff = nil
    }
  }
}
