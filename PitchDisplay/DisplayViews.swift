import CoreImage
import CoreImage.CIFilterBuiltins
import KubbPitch
import KubbRenderer
import SwiftUI

// The Apple TV's screens (docs/TVOS.md), read from a couch: the 1.0 system's ink, paper
// and marigold at television sizes, every control a big focus target for the remote.

@MainActor enum DisplayWords {
  static let host = "Start a pitch for this \(DisplayDevice.word)"
  static let hostLine = "Everyone joins on their phone and throws from there. The \(DisplayDevice.word) shows the match."
  static let watch = "Watch an open game"
  static let watchLine = "Pick a game that is on now and watch it here."
  /// The same way in while versions.json's `openGames` switch is off: no list, a code.
  static let watchCode = "Watch a pitch"
  /// The announcement's close on the TV's start screen.
  static let closeAnnouncement = "CLOSE"
  static let watchCodeLine = "Type a pitch's code and watch it here."
  /// The open games list's line on a TV, which watches and never joins (OpenGames.intro is
  /// the phone's: "Join one and pick a side, or watch a match.").
  static let gamesIntro = "These pitches are open to anyone. Pick one to watch it here."
  static let scan = "Scan to join"
  static let startMatch = "START MATCH"
  static let playAgain = "PLAY AGAIN HERE"
  /// A best-of series' go while it is undecided (the web's word).
  static let nextGame = "NEXT GAME"
  static let back = "BACK"
  static let leave = "LEAVE PITCH"
  static let watching = "Watching"
  static let replay = "REPLAY"
  static let slow = "SLOW MOTION"
  static let hostWaits = "Waiting for the host to start the next match."
  /// A TV updates from its own App Store, and it shows pitches rather than playing them
  /// (QA tvos 9): one plain sentence each, for the site's must-update and a pitch's refusal.
  static let updateOnline = "This \(DisplayDevice.full) needs a newer Throwing Wood to show pitches. Update it in the App Store on this \(DisplayDevice.full)."
  static let updatePitch = "This pitch needs a newer Throwing Wood. Update it in the App Store on this \(DisplayDevice.full)."
  /// The remote's Menu on a pitch the TV hosts or a match being played (QA tvos 2): asked
  /// first, with STAY focused, since leaving hands the pitch to a phone for good.
  static let leaveTitle = "Leave this pitch?"
  static let leaveHosting = "The pitch keeps going on the phones, and one of them becomes its host. This \(DisplayDevice.word) cannot host it again."
  static let leaveWatching = "The match keeps going on the phones."
  static let stay = "STAY"
  /// The iPad's: back to the game from the start screen, and the match's two controls a
  /// tap on the pitch shows (a TV has the remote's Menu and Play/Pause for them).
  static let home = "HOME"
  static let wideView = "WIDE VIEW"
  static let throwersView = "THROWER’S VIEW"
  /// Play online's line under PITCH DISPLAY, on an iPad.
  static let offer = "Stand this iPad where everyone can see it. It shows the match, and everyone joins and throws on their phone."

  /// "Lucky Larch’s turn · They throw 6 batons."
  static func handoff(_ c: MatchNeed.Handoff) -> String {
    HandoffWords.title(c, own: false) + " · " + HandoffWords.throwLine(c, watcher: true)
  }
  static func turns(_ n: Int) -> String { "Won in \(n) \(n == 1 ? "turn" : "turns")." }
  /// A code in fours, so a room can read it out: "k7mp q2rs twxy".
  static func spaced(_ code: String) -> String {
    stride(from: 0, to: code.count, by: 4).map { i in
      let a = code.index(code.startIndex, offsetBy: i)
      return String(code[a..<code.index(a, offsetBy: min(4, code.count - i))])
    }.joined(separator: " ")
  }
  static func status(_ game: OnlinePitch) -> String {
    switch game.stage {
    case .connecting: "Connecting to the pitch…"
    case .reconnecting: "Reconnecting…"
    case .unreachable: "Cannot reach the pitch. Reconnecting…"
    case .notFound, .noGame: "No game here. Nobody is playing on this pitch now."
    case .full: "This pitch is full."
    case .replaced: "This \(DisplayDevice.word) joined this pitch from somewhere else."
    case .kicked: "Taken off this pitch."
    // the pitch takes a newer protocol than this build (PROTOCOL.md section 12 item 12)
    case .update: updatePitch
    case .sealed: "This link holds a recorded match."
    case .namesRefused: "Cannot show this match."
    case .sceneUnavailable(let scene): "This pitch uses a scene this \(DisplayDevice.word) cannot draw (\(scene))."
    case .outOfStep: game.outOfStepLine
    case .lobby, .match: ""
    }
  }
}

extension Color {
  static let displayInk = Color(SceneSkin.day.ink)
  static let displayPaper = Color(SceneSkin.day.paper)
  static let displayGo = Color(SceneSkin.day.accent)
  static let displayOnGo = Color(SceneSkin.day.onAccent)
  static let displayMuted = Color(SceneSkin.day.muted)
  static func team(_ side: String?) -> Color { side == "B" ? Color(SceneSkin.day.teamB) : Color(SceneSkin.day.teamA) }
  static func onTeam(_ side: String?) -> Color { side == "B" ? Color(SceneSkin.day.onTeamB) : Color(SceneSkin.day.onTeamA) }
}

/// A scene's skin as the TV's colours: the day's on the start screen and the lobby, the
/// match's own scene over a match (`SceneSkin`, the iPhone's match-scoped skin).
struct DisplayPaint {
  let ink, paper, go, onGo, muted: Color
  /// Black & White (one bit, so a word cannot stand on a shadow) and Snow: white words on
  /// a white pitch are gone, so a word on the pitch goes on a paper plate (`onPitch`).
  let plated: Bool
  private let a, onA, b, onB: Color
  init(_ skin: SceneSkin, look: String? = nil) {
    plated = skin.mono || look == "snow"
    (ink, paper, go, onGo, muted) = (Color(skin.ink), Color(skin.paper), Color(skin.accent), Color(skin.onAccent), Color(skin.muted))
    (a, onA, b, onB) = (Color(skin.teamA), Color(skin.onTeamA), Color(skin.teamB), Color(skin.onTeamB))
  }
  static let day = DisplayPaint(.day)
  func team(_ side: String?) -> Color { side == "B" ? b : a }
  func onTeam(_ side: String?) -> Color { side == "B" ? onB : onA }
}

extension View {
  /// Words drawn straight on the pitch (the flag, the replay's flag, SLOW MOTION, the
  /// address): paper with a hard ink shadow, or in Black & White and Snow ink on a paper plate.
  @ViewBuilder func onPitch(_ paint: DisplayPaint, shadow: CGFloat) -> some View {
    if paint.plated {
      foregroundStyle(paint.ink)
        .padding(.horizontal, shadow * 3).padding(.vertical, shadow)
        .background(RoundedRectangle(cornerRadius: 8).fill(paint.paper))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(paint.ink, lineWidth: 4))
    } else {
      foregroundStyle(paint.paper).shadow(color: paint.ink, radius: 0, x: shadow, y: shadow)
    }
  }
}

func bigDisplay(_ size: CGFloat) -> Font { .custom("LondrinaSolid-Black", size: size) }
func bigText(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .custom("Inter", size: size).weight(weight) }

/// A paper card with the system's ink line and hard shadow.
struct DisplayPlate<Content: View>: View {
  var paint = DisplayPaint.day
  @ViewBuilder var content: Content
  var body: some View {
    content
      .padding(32)
      .background(RoundedRectangle(cornerRadius: 14).fill(paint.paper))
      .overlay(RoundedRectangle(cornerRadius: 14).stroke(paint.ink, lineWidth: 5))
      .background(RoundedRectangle(cornerRadius: 14).fill(paint.ink).offset(x: 8, y: 8))
  }
}

/// A big focusable button: paper, or marigold for the one go button on a screen; it
/// lifts and takes a thicker line under focus.
struct DisplayButton: View {
  let title: String
  var line: String? = nil
  var go = false
  var paint = DisplayPaint.day
  /// A button inside a card (ADD COMPUTER on a team): smaller words, the same focus.
  var small = false
  let action: () -> Void
  var body: some View {
    Button(action: action) { Label(title: title, line: line, go: go, paint: paint, small: small) }
      .buttonStyle(BareButton())
      .accessibilityLabel(title)
  }
  private struct Label: View {
    let title: String, line: String?, go: Bool, paint: DisplayPaint, small: Bool
    @Environment(\.isFocused) private var focused
    @Environment(\.isEnabled) private var enabled
    var body: some View {
      VStack(alignment: .leading, spacing: 8) {
        Text(title).font(bigDisplay(small ? 30 : line == nil ? 40 : 52)).foregroundStyle(go ? paint.onGo : paint.ink)
        if let line { Text(line).font(bigText(26)).foregroundStyle(paint.ink.opacity(0.8)) }
      }
      .frame(maxWidth: line == nil ? nil : .infinity, alignment: .leading)
      .padding(.horizontal, small ? 24 : 36).padding(.vertical, small ? 10 : line == nil ? 18 : 30)
      .background(RoundedRectangle(cornerRadius: 10).fill(go ? paint.go : paint.paper))
      .overlay(RoundedRectangle(cornerRadius: 10).stroke(paint.ink, lineWidth: focused ? 8 : 4))
      .background(RoundedRectangle(cornerRadius: 10).fill(paint.ink).offset(x: focused ? 10 : 5, y: focused ? 10 : 5))
      .scaleEffect(focused ? 1.06 : 1)
      .opacity(enabled ? 1 : 0.45)
      .animation(.easeOut(duration: 0.15), value: focused)
    }
  }
}

// MARK: - The app

struct DisplayRoot: View {
  @Bindable var model: DisplayModel
  var body: some View {
    ZStack {
      Color(SceneSkin.day.field).ignoresSafeArea()
      switch model.screen {
      case .start: DisplayAttract(model: model)
      case .games: DisplayGames(model: model).displayScaled()
      case .pitch: DisplayPitch(model: model)
      case .play:
        #if os(tvOS)
          if let play = model.play { TVPlayScreen(model: model, play: play) }
        #else
          EmptyView()
        #endif
      }
    }
  }
}

/// The open games list (the pitch server's `GET /open`), a row each, and a code for a
/// pitch that is not listed.
struct DisplayGames: View {
  @Bindable var model: DisplayModel
  @State private var code = ""
  var body: some View {
    VStack(alignment: .leading, spacing: 28) {
      if !model.isOn(.openGames) {
        // versions.json's `openGames` off: the list is hidden, a code still watches
        Text(DisplayWords.watchCode).font(bigDisplay(80)).foregroundStyle(Color.displayInk)
        Text(DisplayWords.watchCodeLine).font(bigText(30)).foregroundStyle(Color.displayInk)
        Spacer(minLength: 0)
      } else {
      Text(OpenGames.title).font(bigDisplay(80)).foregroundStyle(Color.displayInk)
      Text(DisplayWords.gamesIntro).font(bigText(30)).foregroundStyle(Color.displayInk)
      ScrollView {
        VStack(alignment: .leading, spacing: 24) {
          switch model.gamesState {
          case .looking: Text(OpenGames.looking).font(bigText(30))
          case .failed where model.games.isEmpty: Text(OpenGames.failed).font(bigText(30))
          default:
            if model.games.isEmpty { Text(OpenGames.empty).font(bigText(30)) }
          }
          ForEach(model.games) { g in
            DisplayButton(title: "WATCH · " + DisplayWords.spaced(g.pitch), line: OpenGames.line(g, now: model.gamesNow)) {
              model.watch(g.pitch)
            }
            .focused($spot, equals: .game(g.id))
          }
        }
        .padding(24)
      }
      }
      HStack(spacing: 30) {
        TextField("Pitch code or link", text: $code).font(bigText(30)).frame(width: 600)
          .textInputAutocapitalization(.never).autocorrectionDisabled()
          .focused($spot, equals: .code)
          .onSubmit { model.watch(code) }
        DisplayButton(title: "WATCH THIS CODE") { model.watch(code) }.disabled(code.isEmpty)
        Spacer()
        DisplayButton(title: DisplayWords.back) { model.backToStart() }
      }
      if !model.notice.isEmpty { Text(model.notice).font(bigText(28, .bold)) }
    }
    .foregroundStyle(Color.displayInk)
    .padding(80)
    .onRemoteExit { model.backToStart() }
    // the first game takes the focus when the list has one, not the code field (where
    // SELECT opens the keyboard), unless the remote is already somewhere in the list or
    // the field
    .onChange(of: model.games.first?.id, initial: true) { _, first in
      guard let first else { return }
      switch spot {
      case .code?: return
      case .game(let id)? where model.games.contains(where: { $0.id == id }): return
      default: spot = .game(first)
      }
    }
  }
  private enum Spot: Hashable { case game(String), code }
  @FocusState private var spot: Spot?
}

/// A pitch: its lobby (the room's join card when this TV made it), the match, or what
/// stands in their way.
struct DisplayPitch: View {
  @Bindable var model: DisplayModel
  @FocusState private var pictureFocused: Bool
  /// Menu was pressed where leaving needs a yes (`DisplayModel.asksBeforeLeaving`).
  @State private var asking = false
  /// The iPad's two match controls show until then (a tap on the pitch), or nil.
  @State private var controlsUntil: Date?
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
  var body: some View {
    ZStack {
      shown.disabled(asking)
      if asking {
        DisplayLeaveCard(model: model, hosting: model.hostsPitch) { asking = false }.displayScaled()
      }
    }
    .onRemotePlayPause { if !asking { model.wide.toggle() } }
    .onRemoteExit {
      // Menu again on the question is STAY; from the start screen and the screensaver it
      // never asks (they are not this view)
      if asking { asking = false } else if model.asksBeforeLeaving { asking = true } else { model.leave() }
    }
    .onChange(of: model.asksBeforeLeaving) { _, ask in if !ask { asking = false } }
    // STAY gives the match's picture the focus back, or the remote's Menu would reach the
    // system and leave the app
    .onChange(of: asking) { _, now in if !now { pictureFocused = true } }
  }
  @ViewBuilder private var shown: some View {
    ZStack {
      if let game = model.online {
        switch game.stage {
        case .lobby: DisplayLobby(model: model, game: game).displayScaled()
        case .match:
          // the match has no control of its own, but the remote's Menu and Play/Pause go
          // to what has the focus: the picture holds it, or neither would do anything
          DisplayBoard(model: model).ignoresSafeArea()
            .focusable()
            .focusEffectDisabled()
            .focused($pictureFocused)
            .onAppear { pictureFocused = true }
            .accessibilityLabel("The match")
          if !DisplayDevice.isTV {
            // an iPad has no remote: a tap on the pitch shows the match's two controls
            Color.clear.contentShape(Rectangle()).ignoresSafeArea()
              .onTapGesture { showControls() }
              .accessibilityHidden(true)
          }
          DisplayBroadcast(model: model, game: game).displayScaled()
          if !DisplayDevice.isTV, voiceOver || controlsUntil != nil {
            matchControls.displayScaled()
          }
        case .outOfStep: DisplayOutOfStep(model: model, game: game).displayScaled()
        default: DisplayStatus(model: model, text: DisplayWords.status(game), ends: ends(game)).displayScaled()
        }
      } else {
        DisplayStatus(model: model, text: model.notice.isEmpty ? "Connecting to the pitch…" : model.notice, ends: !model.notice.isEmpty)
          .displayScaled()
      }
      if DisplayModel.probing {
        Text(model.probe).font(bigText(14)).opacity(0.01).accessibilityIdentifier("pitch-probe").accessibilityLabel(model.probe)
      }
    }
  }
  /// The iPad's match controls, top centre between the score bug and the replay's chip:
  /// the wide view or the thrower's (the TV's Play/Pause) and LEAVE PITCH (the TV's Menu,
  /// asking first where leaving loses something). They go 5 s after the last tap, and stay
  /// while VoiceOver is on.
  private var matchControls: some View {
    VStack {
      HStack(spacing: 30) {
        DisplayButton(title: model.wide ? DisplayWords.throwersView : DisplayWords.wideView, small: true) {
          model.wide.toggle()
          showControls()
        }
        .accessibilityIdentifier("display-view")
        DisplayButton(title: DisplayWords.leave, small: true) {
          if model.asksBeforeLeaving { asking = true } else { model.leave() }
        }
        .accessibilityIdentifier("display-leave")
      }
      .padding(.top, 54)
      Spacer()
    }
    .frame(maxWidth: .infinity)
  }

  private func showControls() {
    let until = Date().addingTimeInterval(5)
    controlsUntil = until
    Task { @MainActor in
      try? await Task.sleep(for: .seconds(5))
      if controlsUntil == until { controlsUntil = nil }
    }
  }

  private func ends(_ game: OnlinePitch) -> Bool {
    switch game.stage {
    case .connecting, .reconnecting, .unreachable, .lobby, .match: false
    default: true
    }
  }
}

/// "Leave this pitch?" with STAY focused (the remote's SELECT stays), and LEAVE PITCH.
struct DisplayLeaveCard: View {
  let model: DisplayModel
  let hosting: Bool
  let stay: () -> Void
  @FocusState private var stayFocused: Bool
  var body: some View {
    ZStack {
      Color.displayInk.opacity(0.5).ignoresSafeArea()
      DisplayPlate {
        VStack(alignment: .leading, spacing: 30) {
          Text(DisplayWords.leaveTitle).font(bigDisplay(64)).foregroundStyle(Color.displayInk)
          Text(hosting ? DisplayWords.leaveHosting : DisplayWords.leaveWatching).font(bigText(32)).foregroundStyle(Color.displayInk)
            .fixedSize(horizontal: false, vertical: true)
          HStack(spacing: 30) {
            DisplayButton(title: DisplayWords.stay, go: true, action: stay)
              .focused($stayFocused)
              .accessibilityIdentifier("leave-stay")
            DisplayButton(title: DisplayWords.leave) { stay(); model.leave() }
              .accessibilityIdentifier("leave-confirm")
          }
        }
        .frame(width: 1000, alignment: .leading)
      }
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("leave-question")
    }
    .onAppear { stayFocused = true }
  }
}

struct DisplayStatus: View {
  let model: DisplayModel
  let text: String
  let ends: Bool
  @FocusState private var backFocused: Bool
  var body: some View {
    DisplayPlate {
      VStack(alignment: .leading, spacing: 30) {
        Text(text).font(bigDisplay(56)).foregroundStyle(Color.displayInk).fixedSize(horizontal: false, vertical: true)
        // always a way out with the focus on it (and so the remote's Menu works): BACK when
        // the pitch has ended for this TV, LEAVE PITCH while it is still connecting
        DisplayButton(title: ends ? DisplayWords.back : DisplayWords.leave, go: ends) { model.leave() }
          .focused($backFocused)
      }
      .frame(width: 900, alignment: .leading)
    }
    .onAppear { backFocused = true }
    .onChange(of: ends) { backFocused = true }
  }
}

/// The match is out of step (engine 1.5, `OnlinePitch.Stage.outOfStep`; the iPhone's card,
/// TrustWords): the phones wait for the host, so a TV that hosts must be able to take the
/// sender off and start a new match, or the pitch is stuck until it leaves.
struct DisplayOutOfStep: View {
  let model: DisplayModel
  let game: OnlinePitch
  var body: some View {
    DisplayPlate {
      VStack(alignment: .leading, spacing: 30) {
        Text(TrustWords.title).font(bigDisplay(64)).foregroundStyle(Color.displayInk)
        Text(game.outOfStepLine).font(bigText(32)).foregroundStyle(Color.displayInk).fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 30) {
          if game.isHost, !game.observing {
            if let sender = game.outOfStepSender {
              DisplayButton(title: TrustWords.takeOff(sender.name)) { game.takeOff(sender.id) }
            }
            DisplayButton(title: TrustWords.newMatch, go: true) { model.newMatch() }
              .focused($goFocused)
          } else {
            DisplayButton(title: TrustWords.wait, go: true) { game.waitOutOfStep() }
              .focused($goFocused)
          }
          DisplayButton(title: TrustWords.leave) { model.leave() }
        }
      }
      .frame(width: 1100, alignment: .leading)
    }
    .onAppear { goFocused = true }
  }
  @FocusState private var goFocused: Bool
}

// MARK: - The lobby

struct DisplayLobby: View {
  @Bindable var model: DisplayModel
  let game: OnlinePitch
  @FocusState private var startFocused: Bool
  /// The computer seat the host pressed SELECT on: its card (level, across, remove).
  @State private var picked: LobbySeat?
  /// The scene picker is open (SCENE's button: every scene as a picture).
  @State private var choosingScene = false
  /// SCENE's button, to have the focus back when the picker closes.
  @FocusState private var sceneFocused: Bool
  private var hosting: Bool { game.isHost && !game.observing }
  /// START MATCH may be pressed: the kit's `canStart`, and a lineup the engine would take
  /// (not computers alone).
  private var startable: Bool { game.canStart && game.lineupRefusal == nil }
  var body: some View {
    // the picker over the lobby, in the same view tree: its Menu is the picker's, never the
    // pitch's leave (a full-screen cover sent Menu on to the pitch)
    ZStack {
      lobby.disabled(choosingScene).opacity(choosingScene ? 0 : 1)
      if choosingScene, let row = game.optionRows.first(where: { $0.id == "scene" }) {
        let value = SceneID.shown(game.options["scene"] ?? row.choices.first?[0] ?? "day")
        ScenePicker(scenery: game.board.scene.scenery, row: row, value: value) { id in
          choosingScene = false
          sceneFocused = true
          if let id, id != value { model.pick("scene", id) }
        }
      }
    }
  }
  private var lobby: some View {
    HStack(alignment: .top, spacing: 60) {
      VStack(alignment: .leading, spacing: 40) {
        DisplayPlate {
          VStack(alignment: .leading, spacing: 22) {
            Text(DisplayWords.scan).font(bigDisplay(48)).foregroundStyle(Color.displayInk)
            QRCode(text: game.link.url.absoluteString).frame(width: 440, height: 440)
              .accessibilityLabel("Join code for pitch \(game.link.code)")
            Text(DisplayWords.spaced(game.link.code)).font(.system(size: 54, weight: .heavy, design: .monospaced))
              .foregroundStyle(Color.displayInk).accessibilityIdentifier("pitch-code").accessibilityLabel(game.link.code)
            // one line in the join plate's room (about 546 pt): the play. address is wider
            Text(PitchEndpoints.shownLink(game.link.code)).font(bigText(28, .semibold)).foregroundStyle(Color.displayInk)
              .lineLimit(1).minimumScaleFactor(0.8)
          }
        }
        // under the join card, out of the column the teams need
        DisplayButton(title: DisplayWords.leave) { model.leave() }
      }
      VStack(alignment: .leading, spacing: 24) {
        Text(game.observing ? DisplayWords.watching : "The pitch").font(bigDisplay(60)).foregroundStyle(Color.displayInk)
        if model.kiosk { kioskLine }
        HStack(alignment: .top, spacing: 30) {
          team("A")
          team("B")
        }
        // the teams take the height their players need (six a side with a long name each),
        // never drawn past their boxes onto the lines under them
        .fixedSize(horizontal: false, vertical: true)
        let others = game.members.filter { $0.side == nil && !$0.you }
        if !others.isEmpty {
          Text("Also here: " + others.map(\.name).joined(separator: ", ")).font(bigText(28)).foregroundStyle(Color.displayInk)
            .lineLimit(2)
        }
        if hosting {
          // room for START's focus halo before the line beside it
          HStack(spacing: 48) {
            DisplayButton(title: DisplayWords.startMatch, go: true) { model.startMatch() }
              .disabled(!startable)
              .focused($startFocused)
            Text(startLine).font(bigText(28)).foregroundStyle(Color.displayInk).fixedSize(horizontal: false, vertical: true)
              .accessibilityIdentifier("start-line")
          }
          // the whole row's width, so DOWN from either team's ADD COMPUTER lands on START
          .frame(maxWidth: .infinity, alignment: .leading)
          .remoteSection()
          if let scene = game.optionRows.first(where: { $0.id == "scene" }) {
            sceneRow(scene)
          }
          // one game at a time, or best of 3, 5 or 7 (engine 1.13.1)
          if let games = game.optionRows.first(where: { $0.id == "games" }) {
            chips("GAMES", games.choices.map { ($0[0], $0.last ?? $0[0]) }, game.options["games"] ?? "1") {
              model.pick("games", $0)
            }
          }
          if let row = game.computerRow, let option = game.optionRows.first(where: { $0.id == "computer" }) {
            computerRow(row, option)
          }
        } else {
          Text(DisplayWords.hostWaits).font(bigText(30)).foregroundStyle(Color.displayInk)
        }
        // a best-of series' standing between its games (engine 1.13.1)
        if let series = game.lobbySeries {
          Text(series).font(bigText(28, .bold)).foregroundStyle(Color.displayInk)
            .accessibilityIdentifier("lobby-series")
        }
        if let line = game.engineLine { Text(line).font(bigText(28, .bold)).foregroundStyle(Color.displayInk) }
        if !game.note.isEmpty { Text(game.note).font(bigText(28, .bold)).foregroundStyle(Color.displayInk) }
      }
    }
    .padding(.horizontal, 70).padding(.vertical, 56)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    // the remote's focus goes to START MATCH as soon as there is a match to start
    .onChange(of: startable, initial: true) { _, can in if can { startFocused = true } }
    .confirmationDialog(
      picked.map { SeatWords.line($0.name, $0.shownLevel) } ?? "",
      isPresented: Binding(get: { picked != nil }, set: { if !$0 { picked = nil } }),
      titleVisibility: .visible, presenting: picked
    ) { seat in
      seatChoices(seat)
    }
  }

  /// A kiosk pitch (someone scanned the screensaver's code): the countdown to the match
  /// that starts by itself, or what it waits for.
  @ViewBuilder private var kioskLine: some View {
    Group {
      if let n = model.countdownLeft {
        HStack(alignment: .firstTextBaseline, spacing: 24) {
          Text(n > 0 ? KioskWords.startsIn(n) : KioskWords.starting).font(bigDisplay(52)).foregroundStyle(Color.displayOnGo)
            .padding(.horizontal, 24).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.displayGo))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.displayInk, lineWidth: 4))
          if n > 0 { Text(KioskWords.startNow).font(bigText(26)).foregroundStyle(Color.displayInk) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("kiosk-countdown")
        .accessibilityLabel(n > 0 ? KioskWords.startsIn(n) : KioskWords.starting)
      } else if let n = model.backIn {
        Text(KioskWords.backIn(n)).font(bigText(30, .bold)).foregroundStyle(Color.displayInk)
          .accessibilityIdentifier("kiosk-back")
      } else {
        let away = ["A", "B"].contains { game.players($0).contains { $0.member?.connected == false } }
        Text(away ? KioskWords.waitAway : KioskWords.pickTeam).font(bigText(30, .bold)).foregroundStyle(Color.displayInk)
      }
    }
  }

  private var startLine: String {
    func side(_ s: String) -> TVLobbyWords.Side {
      let list = game.players(s)
      return .init(people: list.filter { $0.member != nil }.count, seats: list.filter { $0.seat != nil }.count)
    }
    let computer = game.optionRows.first { $0.id == "computer" }
    let level = computer?.choices.first { $0[0] == game.options["computer"] }?.last
    return TVLobbyWords.startLine(
      a: side("A"), b: side("B"), refusal: game.lineupRefusal, emptyLevel: level, kid: game.kidPitch,
      screen: DisplayDevice.word)
  }

  /// A side of five or six takes a smaller line, so both teams and everything under them
  /// fit the screen.
  private var crowded: Bool { max(game.players("A").count, game.players("B").count) > 4 }

  private func team(_ side: String) -> some View {
    let players = game.players(side)
    let full = players.count >= game.teamMax
    return VStack(alignment: .leading, spacing: crowded ? 4 : 10) {
      HStack(alignment: .firstTextBaseline) {
        Text(game.teamNames[side] ?? "Team \(side)").font(bigDisplay(44)).lineLimit(1).minimumScaleFactor(0.7)
        Spacer(minLength: 12)
        Text(SeatWords.count(players.count, of: game.teamMax)).font(bigText(24, .bold))
      }
      ForEach(players) { entry in
        if let m = entry.member {
          Text(m.name + (m.host ? " · host" : "") + (m.connected ? "" : " · away"))
            .font(bigText(crowded ? 26 : 30, .semibold)).lineLimit(1).minimumScaleFactor(0.75)
            .padding(.horizontal, 12)
        } else if let s = entry.seat {
          if hosting {
            // the remote's way to a seat: focus it, SELECT, and its card says what may change
            Button { picked = s } label: { SeatLine(seat: s, side: side, size: crowded ? 26 : 30) }
              // its own focus (paper and ink), not the plain style's halo, which covered the
              // rows round it
              .buttonStyle(BareButton())
              .accessibilityLabel(s.spoken)
              .accessibilityIdentifier("seat-\(s.id)")
          } else {
            Text(SeatWords.line(s.name, s.shownLevel))
              .font(bigText(crowded ? 26 : 30, .semibold)).lineLimit(1).minimumScaleFactor(0.75)
              .padding(.horizontal, 12)
              .accessibilityLabel(s.spoken)
          }
        }
      }
      if players.isEmpty {
        Text(SeatWords.emptySide(otherHasPlayers: !game.players(side == "A" ? "B" : "A").isEmpty))
          .font(bigText(30)).opacity(0.85).padding(.horizontal, 12)
      }
      if hosting, !full {
        // a computer player last in this team's order, at Club, as many times as the side
        // has room (the engine's six a team, people and computers together)
        DisplayButton(title: SeatWords.add, small: true) { model.addComputer(side) }
          .accessibilityLabel(SeatWords.addLabel(side))
          .accessibilityIdentifier("add-computer-\(side)")
          .padding(.top, 6)
      }
    }
    .foregroundStyle(Color.onTeam(side))
    .frame(width: 500, alignment: .topLeading)
    .frame(minHeight: 230, alignment: .topLeading)
    .padding(.horizontal, 20).padding(.vertical, 22)
    .background(RoundedRectangle(cornerRadius: 12).fill(Color.team(side)))
    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.displayInk, lineWidth: 4))
    // the remote moves within a team before it leaves it
    .remoteSection()
  }

  /// A computer seat's card: its level (the engine's three), across to the other team
  /// while that has room, and Remove.
  @ViewBuilder private func seatChoices(_ seat: LobbySeat) -> some View {
    if seat.shownLevel != "kid" {
      ForEach(SeatWords.seatLevels, id: \.self) { level in
        Button(TVLobbyWords.levelChoice(level, current: level == seat.level)) { model.seatLevel(seat, level) }
      }
    }
    let other = seat.side == "A" ? "B" : "A"
    if game.players(other).count < game.teamMax {
      Button(TVLobbyWords.moveTo(other)) { model.moveSeat(seat, to: other) }
    }
    Button(TVLobbyWords.remove, role: .destructive) { model.removeSeat(seat) }
    Button(TVLobbyWords.cancel, role: .cancel) {}
  }

  /// SCENE: the scene now as its picture and name, a button that opens every scene as a
  /// picture to pick from (the owner, 2026-12-04: the row of nine names scrolled off the
  /// column and over the join card).
  private func sceneRow(_ row: MatchOption) -> some View {
    let value = SceneID.shown(game.options["scene"] ?? row.choices.first?[0] ?? "day")
    let name = row.choices.first { $0[0] == value }?.last ?? SceneID.entry(value).name
    return HStack(spacing: 18) {
      Text("SCENE").font(bigText(24, .bold)).foregroundStyle(Color.displayInk).padding(.trailing, 16)
      Button { choosingScene = true } label: {
        ScenePostcardButton(scenery: game.board.scene.scenery, id: value, name: name, wide: true)
      }
      .buttonStyle(BareButton())
      .focused($sceneFocused)
      .accessibilityLabel("Scene, " + name)
      .accessibilityHint("Choose the scene")
      .accessibilityIdentifier("scene-choose")
    }
    .padding(12)
    .remoteSection()
  }

  /// The Computer row beside the seats (the iPhone's ComputerRow, SeatWords.computerRow):
  /// the level of the computer on an empty side, or with no empty side and a seat on the
  /// pitch the Kid match switch.
  @ViewBuilder private func computerRow(_ form: SeatWords.ComputerRow, _ option: MatchOption) -> some View {
    let value = game.options["computer"] ?? ""
    if form == .empty {
      chips(SeatWords.label(form).uppercased(), option.choices.map { ($0[0], $0.last ?? $0[0]) }, value) {
        model.pick("computer", $0)
      }
    } else {
      chips(SeatWords.label(form).uppercased(), SeatWords.kidSwitch, value == "kid" ? "on" : "off") {
        model.pick("computer", SeatWords.kidValue(on: $0 == "on"))
      }
    }
  }

  private func chips(_ label: String, _ choices: [(String, String)], _ value: String, pick: @escaping (String) -> Void)
    -> some View
  {
    ScrollView(.horizontal) {
      HStack(spacing: 18) {
        Text(label).font(bigText(24, .bold)).foregroundStyle(Color.displayInk).padding(.trailing, 16)
        ForEach(choices, id: \.0) { choice in
          let on = choice.0 == value
          Button { pick(choice.0) } label: { SceneChip(name: choice.1, picked: on) }
            .buttonStyle(BareButton())
            .accessibilityLabel(choice.1 + (on ? ", selected" : ""))
        }
      }
      .padding(12)
    }
    .scrollClipDisabled()
    .remoteSection()
  }
}

/// Every scene as a picture to pick from, three by three, the one in play marked (the
/// lobby's SCENE). SELECT picks and closes; Menu closes with nothing changed.
struct ScenePicker: View {
  let scenery: PitchScene
  let row: MatchOption
  let value: String
  let done: (String?) -> Void
  @FocusState private var focused: String?
  var body: some View {
    ZStack {
      Color.displayPaper.ignoresSafeArea()
      // three rows of three inside the TV's 1080 points, with room for the focus's lift
      VStack(spacing: 24) {
        Text("Choose the scene").font(bigDisplay(56)).foregroundStyle(Color.displayInk)
        Grid(horizontalSpacing: 40, verticalSpacing: 26) {
          ForEach(Array(stride(from: 0, to: row.choices.count, by: 3)), id: \.self) { start in
            GridRow {
              ForEach(row.choices[start..<min(start + 3, row.choices.count)], id: \.self) { choice in
                let id = choice[0], name = choice.last ?? id
                Button { done(id) } label: {
                  ScenePostcardButton(scenery: scenery, id: id, name: name, picked: SceneID.shown(id) == value)
                }
                .buttonStyle(BareButton())
                .focused($focused, equals: id)
                .accessibilityLabel(name + (SceneID.shown(id) == value ? ", selected" : ""))
                .accessibilityIdentifier("scene-\(id)")
              }
            }
          }
        }
        .remoteSection()
        if !DisplayDevice.isTV {
          // an iPad has no Menu button
          DisplayButton(title: DisplayWords.back) { done(nil) }
        }
      }
      .padding(.horizontal, 70).padding(.vertical, 36)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .displayScaled()
    }
    .onAppear { focused = row.choices.first { SceneID.shown($0[0]) == value }?[0] ?? row.choices.first?[0] }
    .onRemoteExit { done(nil) }
  }
}

/// A scene's postcard (the iPhone's scene tile picture, `PitchScene.postcard`) with its
/// name under it, or beside it in the lobby's SCENE row; the game's own focus: a thicker
/// ink line and a lift, the scene in play inverted.
struct ScenePostcardButton: View {
  let scenery: PitchScene
  let id: String
  let name: String
  var picked = false
  /// The lobby's one-line form: a smaller picture, the name and CHOOSE beside it.
  var wide = false
  @Environment(\.isFocused) private var focused
  var body: some View {
    let picture = Canvas { ctx, size in
      ctx.withCGContext { cg in
        PitchRenderer.draw(
          in: cg, size: size, camera: PitchScene.postcard, scene: scenery.dressed(id), look: id, scenery: true)
      }
    }
    let label = Text(name.uppercased()).font(bigDisplay(30))
      .foregroundStyle(picked ? Color.displayOnGo : Color.displayInk)
    Group {
      if wide {
        HStack(spacing: 0) {
          picture.frame(width: 160, height: 96)
          Rectangle().fill(Color.displayInk).frame(width: 4)
          HStack(spacing: 18) {
            label
            Text("CHOOSE").font(bigText(22, .bold)).foregroundStyle(Color.displayInk.opacity(0.75))
          }
          .padding(.horizontal, 22)
          .frame(maxHeight: .infinity)
          .background(Color.displayPaper)
        }
        .frame(height: 96)
      } else {
        VStack(spacing: 0) {
          picture.frame(width: 340, height: 204)
          Rectangle().fill(Color.displayInk).frame(height: 4)
          label.padding(.vertical, 8).frame(maxWidth: .infinity)
            .background(picked ? Color.displayGo : Color.displayPaper)
        }
        .frame(width: 340)
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.displayInk, lineWidth: focused ? 8 : 4))
    .background(RoundedRectangle(cornerRadius: 10).fill(Color.displayInk).offset(x: focused ? 10 : 5, y: focused ? 10 : 5))
    .scaleEffect(focused ? 1.05 : 1)
    .animation(.easeOut(duration: 0.15), value: focused)
  }
}

/// A button that draws only its label (which draws its own focus, the game's ink and
/// paper): no system lift, halo or glass. Every button on the TV and the pitch display uses
/// it (the owner, 2026-12-04: the system's glass round the focused button "looks really
/// strange"); a press dims it a moment.
struct BareButton: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.opacity(configuration.isPressed ? 0.8 : 1)
  }
}

/// A computer seat on its team's card, for the host: "Bold Birch · computer · Club", a
/// focus target that lifts onto paper under the remote's focus.
private struct SeatLine: View {
  let seat: LobbySeat
  let side: String
  let size: CGFloat
  @Environment(\.isFocused) private var focused
  var body: some View {
    Text(SeatWords.line(seat.name, seat.shownLevel))
      .font(bigText(size, .semibold)).lineLimit(1).minimumScaleFactor(0.75)
      .foregroundStyle(focused ? Color.displayInk : Color.onTeam(side))
      .padding(.horizontal, 12).padding(.vertical, 2)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(RoundedRectangle(cornerRadius: 8).fill(focused ? Color.displayPaper : Color.clear))
      .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.displayInk, lineWidth: focused ? 5 : 0))
      .scaleEffect(focused ? 1.03 : 1)
      .animation(.easeOut(duration: 0.15), value: focused)
  }
}

struct SceneChip: View {
  let name: String
  let picked: Bool
  @Environment(\.isFocused) private var focused
  var body: some View {
    Text(name.uppercased()).font(bigDisplay(28))
      .foregroundStyle(picked ? Color.displayOnGo : Color.displayInk)
      .padding(.horizontal, 20).padding(.vertical, 10)
      .background(RoundedRectangle(cornerRadius: 8).fill(picked ? Color.displayGo : Color.displayPaper))
      .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.displayInk, lineWidth: focused ? 6 : 3))
      .scaleEffect(focused ? 1.08 : 1)
  }
}

/// The join link as a QR code, black on white with its quiet zone (the screensaver's on
/// the paper colour, which a TV left on is kinder to than white).
struct QRCode: View {
  let text: String
  var ground = Color.white
  var body: some View {
    if let image = Self.image(text) {
      Image(decorative: image, scale: 1).interpolation(.none).resizable().scaledToFit()
        .colorMultiply(ground)
        .padding(ground == .white ? 24 : 14).background(ground)
    }
  }
  static func image(_ text: String) -> CGImage? {
    let filter = CIFilter.qrCodeGenerator()
    filter.message = Data(text.utf8)
    filter.correctionLevel = "M"
    guard let out = filter.outputImage else { return nil }
    return CIContext().createCGImage(out, from: out.extent)
  }
}

// MARK: - The match

/// The broadcast over the pitch: the score bug, the thrower's lower third, the flag a throw
/// ends on, the replay's chip and the winner card. Nothing here takes a throw.
struct DisplayBroadcast: View {
  @Bindable var model: DisplayModel
  let game: OnlinePitch
  @FocusState private var againFocused: Bool
  /// The match's own scene's colours (Black & White stays one bit).
  private var paint: DisplayPaint { DisplayPaint(SceneSkin.of(model.show.look), look: model.show.look) }
  var body: some View {
    let s = model.show
    ZStack {
      VStack {
        HStack(alignment: .top) {
          scoreBug(s)
          Spacer()
          if let r = s.replay {
            VStack(alignment: .trailing, spacing: 6) {
              Text(DisplayWords.replay).font(bigDisplay(48)).foregroundStyle(paint.onGo)
                .padding(.horizontal, 26).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(paint.go))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(paint.ink, lineWidth: 4))
              Text(r).font(bigDisplay(36)).onPitch(paint, shadow: 3)
            }
            .accessibilityElement(children: .combine).accessibilityLabel("Replay, \(r)")
            .accessibilityIdentifier("replay")
          } else if s.slow {
            Text(DisplayWords.slow).font(bigDisplay(36)).onPitch(paint, shadow: 3)
          }
        }
        if model.kiosk, s.winner == nil, model.kioskPeople == 0, let n = model.backIn {
          Text(KioskWords.emptyMatch(n)).font(bigText(28, .bold)).foregroundStyle(paint.ink)
            .padding(.horizontal, 24).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 8).fill(paint.paper))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(paint.ink, lineWidth: 3))
            .padding(.top, 20)
            .accessibilityIdentifier("kiosk-back")
        }
        if let stale = s.stale {
          Text(stale).font(bigDisplay(44)).foregroundStyle(paint.onGo)
            .padding(.horizontal, 26).padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 8).fill(paint.go))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(paint.ink, lineWidth: 4))
            .padding(.top, 24)
            .accessibilityIdentifier("out-of-step")
        }
        Spacer()
        if let flag = s.flag, s.replay == nil, s.winner == nil {
          Text(flag).font(bigDisplay(110)).onPitch(paint, shadow: 6)
            .accessibilityIdentifier("flag")
        }
        Spacer()
        HStack(alignment: .bottom) {
          lowerThird(s)
          Spacer()
          Text(PitchEndpoints.shownLink(game.link.code)).font(bigText(24, .semibold)).onPitch(paint, shadow: 2)
        }
      }
      .padding(.horizontal, 80).padding(.vertical, 54)
      if let w = s.winner { winnerCard(s, w) }
    }
  }

  private func scoreBug(_ s: Broadcast) -> some View {
    HStack(spacing: 0) {
      ForEach(["A", "B"], id: \.self) { side in
        HStack(spacing: 16) {
          Text(s.teams[side] ?? "Team \(side)").font(bigDisplay(34)).lineLimit(1)
          Text(s.standing[side].map(String.init) ?? "–").font(bigDisplay(44))
            .frame(minWidth: 56).padding(.horizontal, 10)
            .background(RoundedRectangle(cornerRadius: 6).fill(paint.paper))
            .foregroundStyle(paint.ink)
        }
        .foregroundStyle(paint.onTeam(side))
        .padding(.horizontal, 20).padding(.vertical, 10)
        .background(paint.team(side))
        .overlay(alignment: .bottom) {
          // the throwing side's underline in the side's own word colour: the go colour is
          // Team A's own in the Park (marigold on marigold) and Team B's in Black & White
          // (black on black), where it could not be seen
          if s.throwing == side { Rectangle().fill(paint.onTeam(side)).frame(height: 8) }
        }
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: 10))
    .overlay(RoundedRectangle(cornerRadius: 10).stroke(paint.ink, lineWidth: 4))
    .accessibilityElement(children: .combine)
    // every kubb standing on each side's half, field kubbs too (`need.standing`, the
    // iPhone's header numbers): the iPhone's words (QA tvos 4)
    .accessibilityLabel(
      HeaderWords.counts(a: s.standing["A"] ?? 0, b: s.standing["B"] ?? 0, teamA: s.teams["A"], teamB: s.teams["B"]))
    .accessibilityIdentifier("score-bug")
  }

  @ViewBuilder private func lowerThird(_ s: Broadcast) -> some View {
    if let handoff = s.handoff {
      Text(handoff).font(bigDisplay(40)).foregroundStyle(paint.ink)
        .padding(.horizontal, 30).padding(.vertical, 16)
        .background(RoundedRectangle(cornerRadius: 10).fill(paint.paper))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(paint.ink, lineWidth: 4))
    } else if let thrower = s.thrower, s.winner == nil {
      VStack(alignment: .leading, spacing: 4) {
        Text(s.line).font(bigText(24, .bold)).foregroundStyle(paint.onTeam(s.throwing)).textCase(.uppercase)
        Text(thrower).font(bigDisplay(52)).foregroundStyle(paint.onTeam(s.throwing))
      }
      .padding(.horizontal, 30).padding(.vertical, 14)
      .background(RoundedRectangle(cornerRadius: 10).fill(paint.team(s.throwing)))
      .overlay(RoundedRectangle(cornerRadius: 10).stroke(paint.ink, lineWidth: 4))
      .accessibilityElement(children: .combine)
    }
  }

  private func winnerCard(_ s: Broadcast, _ name: String) -> some View {
    DisplayPlate(paint: paint) {
      VStack(alignment: .leading, spacing: 24) {
        Text("GAME").font(bigText(26, .bold)).foregroundStyle(paint.muted)
        Text("\(name) wins").font(bigDisplay(96)).foregroundStyle(paint.ink)
        // a best-of series' standing with the game just won (engine 1.13.1)
        if let series = game.winnerSeries {
          Text(series.line).font(bigText(32, .bold)).foregroundStyle(paint.ink)
            .accessibilityIdentifier("winner-series")
        }
        if let line = s.winnerLine { Text(line).font(bigText(32)).foregroundStyle(paint.ink) }
        if model.kiosk, let n = model.backIn {
          Text(KioskWords.backIn(n)).font(bigText(26)).foregroundStyle(paint.muted)
            .accessibilityIdentifier("kiosk-back")
        }
        HStack(spacing: 30) {
          DisplayButton(title: DisplayWords.leave, paint: paint) { model.leave() }
          if game.isHost && !game.observing {
            DisplayButton(
              title: game.winnerSeries?.next == true ? DisplayWords.nextGame : DisplayWords.playAgain, go: true,
              paint: paint
            ) { model.playAgain() }
              .focused($againFocused)
              .onAppear { againFocused = true }
          }
        }
      }
      .frame(width: 900, alignment: .leading)
    }
    .accessibilityIdentifier("winner")
  }
}
