import KubbRenderer
import KubbPitch
import SwiftUI

extension GameModel {
  func runOnline(_ body: @escaping @MainActor () async throws -> Void) {
    let owner = online
    Task {
      do { try await body() } catch {
        guard online === owner else { return }
        reportError(error)
        // revision 2: a lobby change mid-match is the host's (the pitch's `not-host` on a
        // `set`), in the web's words
        if let e = error as? PitchError, e.code == "not-host", e.re == "set" {
          self.error = TrustWords.hostOnlyDuringMatch
        } else {
          self.error = "The pitch did not take that. Try again."
        }
      }
    }
  }
  #if targetEnvironment(simulator)
    func beginReview(_ mode: String) {
      switch mode {
      case "entry", "opengames": screen = .onlineEntry
      case "games": screen = .onlineGames
      case "join": screen = .join
      // the making card (3.0): a guest's Quick Pitch, or a lasting pitch's (with
      // REVIEW_ACCOUNT), the second with Open, nearby and a PIN typed
      case "make", "makenearby":
        making = MakingState(scene: "beach")
        if mode == "makenearby" {
          making?.mode = .nearby
          making?.pin = "4071"
        }
        makingReturn = .onlineEntry
        screen = .makePitch
      default:
        let env = ProcessInfo.processInfo.environment
        guard let link = PitchLink(env["PITCH_CODE"] ?? "") else {
          screen = .invalidLink
          return
        }
        name = "Brave Birch"
        // an observer: watching a match, between matches, or on an empty pitch
        let observe = ["observe", "observemoved", "watchcard", "noGame"].contains(mode)
        enter(link.observing(observe), create: mode == "host" || mode == "share")
      }
    }
    /// PIN_REVIEW: the card a pitch with a PIN shows someone new, with invented names and
    /// no pitch behind it. `gate`: asked, two numbers typed; `wrong`: four typed and
    /// refused; `wait`: five wrong tries. (`host` is the lobby's row: ONLINE_REVIEW=host.)
    func beginPinReview(_ mode: String) {
      name = "Brave Birch"
      let ask = { (why: PinAsk.Why) in
        PinAsk(why: why, retry: why == .wait ? 600_000 : nil, name: "Frosty Lantern", scene: "snow", host: "Salty Moss")
      }
      let gate = PinGate(ask(.needed))
      switch mode {
      case "wrong", "wait":
        for d in [1, 1, 1, 1] { gate.press(.digit(d)) }
        gate.ask(ask(mode == "wait" ? .wait : .wrong))
      default:
        for d in [4, 0] { gate.press(.digit(d)) }
      }
      reviewPinGate = gate
      screen = .pitch
    }
  #endif
}

struct OnlineCards: View {
  @Bindable var model: GameModel
  @Environment(\.screenGeometry) private var screen
  var body: some View {
    if screen.columns, model.screen == .pitch, let online = model.online, online.stage == .lobby, !online.observing,
      !(model.welcomeCode == online.link.code && !online.isHost)
    {
      // the lobby in two columns (LobbyCard's ColumnsCard), in a window at least 1100 by 600
      LobbyCard(model: model, online: online, columnsButtons: AnyView(buttons))
    } else {
      card
    }
  }

  private var card: some View {
    CardScreen(width: 400) {
     VStack(alignment: .leading, spacing: 12) {
      switch model.screen {
      case .onlineEntry where model.update.blocksOnline:
        // older than the oldest that plays online (versions.json): one card, why and UPDATE
        UpdateOnlineRows()
      case .onlineEntry:
        OnlineEntryRows(model: model)
      case .onlineGames:
        YourGamesSection(model: model)
      case .join:
        JoinCodeRows(model: model)
      case .invalidLink: connection(.notFound)
      default:
        if let online = model.online {
          if online.stage == .lobby && online.observing {
            WatchCard(model: model, online: online)
          } else if online.stage == .lobby, model.welcomeCode == online.link.code, !online.isHost {
            WelcomeCard(model: model, online: online)
          } else if online.stage == .lobby {
            LobbyCard(model: model, online: online)
          } else {
            connection(online.stage)
          }
        }
      }
     }
    } buttons: {
      buttons
    }
  }

  /// HOME quiet at the left; the lobby's START, go, at the right for the host.
  private var buttons: some View {
    ButtonRow {
      // Join with a code has its own CANCEL, as the board draws it
      if model.screen != .join { QuietButton("HOME", action: model.home) }
    } trailing: {
      if model.screen == .onlineGames {
        Button("BACK") { model.screen = .onlineEntry }.buttonStyle(WoodButton())
      } else if model.screen == .onlineEntry, model.update.blocksOnline {
        UpdateButton(model: model, accent: true)
      } else if model.screen == .pitch, let online = model.online, online.stage == .lobby,
        VersionWords.asksToUpdate(online.engineLine)
      {
        // this app is the one behind on the pitch, host or not: the way to the newest
        // (START could not start the match anyway: no engine everyone shares)
        UpdateButton(model: model, accent: true)
      } else if model.screen == .pitch, let online = model.online, online.stage == .lobby, !online.observing,
        online.isHost
      {
        LobbyStart(model: model, online: online)
      }
    }
  }

  @ViewBuilder private func connection(_ stage: OnlinePitch.Stage) -> some View {
    switch stage {
    case .notFound:
      // the States board: what happened, and the way on
      Text(TrustWords.noPitchTitle).cardTitle()
      Text(TrustWords.noPitch).fixedSize(horizontal: false, vertical: true)
      // JOIN ANOTHER, Join with a code (2.1.2, the web's #342)
      Button(JoinWords.another) { model.openJoinCode() }.buttonStyle(WoodButton(accent: true))
    case .full:
      Text(TrustWords.fullTitle).cardTitle()
      Text(TrustWords.full).fixedSize(horizontal: false, vertical: true)
      // WATCH as the go: a watcher takes a seat when one opens
      if let online = model.online, !online.observing {
        Button("WATCH") { model.enter(online.link.observing(true), create: false) }
          .buttonStyle(WoodButton(accent: true))
      }
    case .unreachable:
      Text("Cannot reach the server").cardTitle()
      Text("Check your connection. The pitch will rejoin when it can.")
    case .replaced:
      Text("Open somewhere else").cardTitle()
      Text("Your place has been opened on another connection.")
    case .kicked:
      Text(TrustWords.kickedTitle).cardTitle()
      Text(TrustWords.kicked)
    case .update:
      // the pitch takes a newer protocol than this build (PROTOCOL.md section 12 item 12):
      // the way to the App Store, and nothing that joins again
      Text(TrustWords.updateTitle).cardTitle()
      Text(TrustWords.update).fixedSize(horizontal: false, vertical: true)
        .onAppear { AppCounter.shared.count(.action(.updateRequiredShown)) }
      UpdateButton(model: model, accent: true)
    case .noGame:
      // an observer's join made the pitch: it has left at once (the web's words, but
      // for where the open games are listed here)
      if let online = model.online { Text("PITCH \(online.link.code)").labelStyle() }
      Text("No game here").cardTitle()
      Text("Nobody is playing on this pitch. Open games are listed on the Play online screen.")
      if let online = model.online {
        Button("JOIN THIS PITCH") { model.enter(online.link.observing(false), create: false) }
          .buttonStyle(WoodButton(accent: true))
      }
    case .sceneUnavailable(let message):
      Text("Cannot show this match").cardTitle()
      Text(message).fixedSize(horizontal: false, vertical: true)
      if let online = model.online, online.isHost && !online.observing {
        Button(TrustWords.newMatch) { model.runOnline { try await online.rematch() } }
          .buttonStyle(WoodButton(accent: true))
      }
    case .faded(let name, let scene):
      // 3.0 (PROTOCOL.md 4d): pulled up, or long unplayed; its games are kept
      if let scene, let row = model.offline?.options.cardRows([:]).first(where: { $0.id == "scene" }),
        let scenery = model.offline?.scene.scenery
      {
        ScenePlate(scenery: scenery, id: scene, name: row.choices.first { $0.first == scene }?.last ?? scene)
      }
      if let name { Text(name).labelStyle() }
      Text(FadedWords.title).cardTitle()
      Text(FadedWords.text).fixedSize(horizontal: false, vertical: true)
      Button("START A PITCH") { model.startPitch() }.buttonStyle(WoodButton(accent: true))
    case .namesRefused:
      // a match holding a name the game did not make (a forged start): not shown
      if let online = model.online { Text("PITCH \(online.link.code)").labelStyle() }
      Text(NameWords.badMatchTitle).cardTitle()
      Text(NameWords.badMatch).fixedSize(horizontal: false, vertical: true)
    case .outOfStep:
      // engine 1.5.0: an action refused, or a state that could not be checked; nothing
      // more is sent for this match (TrustWords, the web's words): a player waits or leaves,
      // the host may also take the sender off or start a new match
      if let online = model.online {
        Text("PITCH \(online.link.code)").labelStyle()
        Text(TrustWords.title).cardTitle()
        Text(online.outOfStepLine).fixedSize(horizontal: false, vertical: true)
        if online.isHost, !online.observing {
          if let sender = online.outOfStepSender, online.houseLevel == nil {
            Button(TrustWords.takeOff(sender.name)) { online.takeOff(sender.id) }
              .buttonStyle(WoodButton())
          }
          Button(TrustWords.newMatch) { model.runOnline { try await online.rematch() } }
            .buttonStyle(WoodButton(accent: true))
        } else {
          Button(TrustWords.wait) { online.waitOutOfStep() }.buttonStyle(WoodButton(accent: true))
        }
        QuietButton(TrustWords.leave, action: model.home)
      }
    case .reconnecting:
      Text("Reconnecting").cardTitle()
      Text("Rejoining your place on the pitch…")
    default:
      Text("Connecting").cardTitle()
      Text("Joining the pitch…")
    }
  }
}

/// The lobby (the 1.0 design: the one-line name row; every two to four way option a
/// segmented bar, five or more a plain button that opens its list). START is the host's,
/// go, in the card's pinned button row (`LobbyStart`).
/// Play online's rows: START A PITCH, JOIN WITH A CODE, the pitch display, YOUR ONLINE
/// GAMES and Playing now. Its own card, and on a wide home (a window at least 1100 by 600)
/// the right of the two cards at the foot (HomeOnline).
struct OnlineEntryRows: View {
  let model: GameModel
  /// The tag Find by tag opened (3.0).
  @State private var finding: TagOpen?
  var body: some View {
    Text("Play online").cardTitle()
    Button("START A PITCH") { model.startPitch() }.buttonStyle(
      WoodButton(accent: true))
    // Join with a code (2.1.2, the Arriving board), under START A PITCH
    Button(JoinWords.open) { model.openJoinCode() }.buttonStyle(WoodButton())
    if model.offersDisplay {
      // the Apple TV's pitch display on a spare iPad (docs/ONLINE.md "An iPad as the pitch display")
      Button("PITCH DISPLAY") { model.openDisplay() }.buttonStyle(WoodButton())
        .accessibilityHint(DisplayWords.offer)
      Text(DisplayWords.offer).fixedSize(horizontal: false, vertical: true)
    }
    // Find by tag (3.0; the web's home card, under Join with a code), while accounts are on
    if model.account.isOn {
      FindTagForm { finding = TagOpen(tag: $0) }
        .sheet(item: $finding) { f in
          TagSheet(model: model, start: f.tag) { finding = nil }
        }
        .onAppear {
          #if targetEnvironment(simulator)
            // the review pictures' tag page (TAG_REVIEW game or nothing; TagSheet's TagReview)
            if ProcessInfo.processInfo.environment["TAG_REVIEW"] != nil { finding = TagOpen(tag: "#G4MEZ7WX") }
          #endif
        }
    }
    // Your online games (YourGamesCard.swift), kept on this device
    Button(OnlineGameWords.button) { model.screen = .onlineGames }.buttonStyle(WoodButton())
    // Playing now (2.1: the house pitches, Join, Watch; the older Open games list from a
    // server without them), unless versions.json's `openGames` switch is off (a link or
    // code still joins and watches)
    if model.isOn(.openGames) { PlayingNowSection(model: model) }
  }
}

struct LobbyCard: View {
  let model: GameModel, online: OnlinePitch
  @State private var copied = false
  /// The member the host is asked about taking off this pitch.
  @State private var takingOff: PitchMember?
  /// The player whose sheet is up (2.1.2, the Player board).
  @State private var player: PlayerWho?
  /// A window at least 1100 by 600: the card is the lobby's own `ColumnsCard`, with these
  /// buttons at its foot (OnlineCards' row); else its rows go in OnlineCards' card.
  var columnsButtons: AnyView? = nil
  var body: some View {
    if let buttons = columnsButtons {
      // 2.1.2, the Desktop and iPad boards' lobby (the web's `.lobby-cols`): the pitch, its
      // name, SHARE, You are, Throw, the teams, the hollers and Watching at the left; this
      // pitch's games, the match's options and About this pitch at the right; the notes
      // across the foot over START. Each column scrolls on its own, so START is in reach.
      ColumnsCard(split: .lobby) {
        main
      } side: {
        side(columns: true)
      } tail: {
        tail
      } buttons: {
        buttons
      }
    } else {
      main
      side(columns: false)
      tail
    }
  }

  /// The pitch and its people (the web's `.lobby-main`).
  @ViewBuilder private var main: some View {
    Text("Pitch lobby").cardTitle()
      // a name opens that player's sheet (PlayerSheet.swift)
      .sheet(item: $player) { who in PlayerSheet(who: who, mute: muteHollers(who)) { player = nil } }
      .onAppear {
        #if targetEnvironment(simulator)
          // the review pictures' sheets (the Player board), invented players
          if let kind = ProcessInfo.processInfo.environment["PLAYER_REVIEW"] {
            // REVIEW_MUTED: the person's hollers muted (the Hollers board's frame 6)
            if ProcessInfo.processInfo.environment["REVIEW_MUTED"] != nil { online.mute(PlayerWho.review(kind).id, true) }
            player = PlayerWho.review(kind)
          }
        #endif
      }
      // each change the host makes to a seat is said once (SeatWords.says)
      .onChange(of: online.seatNews?.count) {
        if let text = online.seatNews?.text { AccessibilityNotification.Announcement(text).post() }
      }
    // what the pitch goes by (3.0, web #408): a house pitch's fixed name and its level,
    // a typed name, else its tag; never a spun name (the web's lobby.js)
    if let title = online.pitchTitle ?? (online.houseLevel != nil ? "" : nil) {
      HStack(spacing: 8) {
        if !title.isEmpty {
          Text(title).font(displayFont(22, relativeTo: .title3))
            .accessibilityIdentifier("lobby-pitch-name")
        }
        if let level = online.houseLevel {
          Text(PlayingNow.houseTag(level)).modifier(Tag())
        }
        Spacer(minLength: 4)
      }
      // its tag under its name, with COPY; a pitch with no name shows its tag once, above
      TagLine(tag: online.pitchName == nil ? nil : online.pitchTag, id: "lobby-pitch-tag")
    }
    // tonight's running score (2.1.2, No Games setting)
    TonightLine(online: online)
    Text(online.link.url.absoluteString).font(.system(size: 14, design: .monospaced)).textSelection(.enabled)
    HStack {
      ShareLink(item: online.link.url) { Label("SHARE", systemImage: "square.and.arrow.up") }
      Button(copied ? "COPIED" : "COPY") {
        UIPasteboard.general.string = online.link.url.absoluteString
        copied = true
      }
    }.buttonStyle(WoodButton())
    // Follow a pitch (PushAlerts.swift): signed in only, never a house pitch (never
    // followed); in About this pitch where it shows
    if online.houseLevel == nil, !aboutShown { WatchPitchButton(model: model, code: online.link.code) }
    // the name is the device's (Settings): the pitch hears a change at once
    PlayerLine(model: model)
    // the person's throw (engine 1.3), where the lobby's engine has one: told to the
    // pitch at once (`me.throw`) and shown beside each player's name
    if online.members.contains(where: { $0.you && $0.throwLevel != nil }) { ThrowRow(model: model) }
    // the two teams (2.1.2 "Fewer boxes", the web's .teams): side by side with a hairline
    // between them; with a bot on the pitch one over the other, the hairline across, so a
    // seat's row has the card's width
    if online.players("A").contains(where: { $0.seat != nil }) || online.players("B").contains(where: { $0.seat != nil }) {
      VStack(alignment: .leading, spacing: 8) {
        team("A")
        Rule()
        team("B")
      }
    } else {
      HStack(alignment: .top, spacing: 10) {
        team("A").frame(maxWidth: .infinity, alignment: .topLeading)
        Rectangle().fill(Color.woodHairline).frame(width: TW.hairline).accessibilityHidden(true)
        team("B").frame(maxWidth: .infinity, alignment: .topLeading)
      }
      .fixedSize(horizontal: false, vertical: true)
    }
    // hollers between games (the Hollers board): READY!, ONE MORE?, GOOD GAME!, HANG ON,
    // each shown on its sender's row for four seconds; never an observer's, nor with
    // Hollers off
    if !online.observing, online.hollersOn, model.holler != nil {
      LobbyHollers(online: online)
    }
    let watching = online.members.filter { $0.side == nil }
    HStack {
      Text("Watching").labelStyle()
      Spacer()
      if online.members.contains(where: { $0.you && $0.side != nil }) {
        Button("SIT OUT") { model.runOnline { try await online.team(nil) } }.buttonStyle(WoodButton())
      }
    }
    if watching.isEmpty {
      // the web's #409: plain words where nobody is off the teams
      Text(LobbyWords.noneWatching).font(bodyFont(15)).foregroundStyle(Color.woodMuted)
        .accessibilityIdentifier("watch-none")
    }
    ForEach(watching) { row($0) }
  }

  /// This pitch's games, the match's options and About this pitch (the web's
  /// `.lobby-side`); in columns no rule at the column's head.
  @ViewBuilder private func side(columns: Bool) -> some View {
    // the pitch's games, from one (2.1.2: THIS PITCH'S GAMES)
    PitchGamesButton(online: online)
    if !columns || !online.games.isEmpty { Rule() }
    // Who can join, until About this pitch shows Who can find it (2.1.2, the web's #340)
    if !aboutShown {
    FormRow("Who can join") { full in
      // 3.0: who can join is the pitch's, fixed when it was made
      if online.isHost, online.houseLevel == nil, !online.pitchFixed {
        Segmented(
          label: "Who can join", choices: [(false, "Invite only"), (true, "Open")],
          value: Binding(
            get: { online.isOpen },
            set: { on in model.runOnline { try await online.access(open: on) } }),
          full: full)
      } else {
        Text(online.isOpen ? "Open" : "Invite only").font(bodyFont(15, .bold))
      }
    }
    .hairlineRow()
    // the PIN under it (2.1.2): About this pitch carries it where that shows
    if online.pinRowNote != nil { PinRow(model: model, online: online).hairlineRow() }
    }
    // a house pitch's bots stay at its level (PROTOCOL.md 4b): no Bot level row there
    ForEach(online.optionRows.filter { $0.id != "computer" || (online.computerRow != nil && online.houseLevel == nil) }) { option in
      // a scene this build does not draw shows as the day it is drawn as, and is
      // kept in the room until the host picks another
      let value = option.id == "scene" ? SceneID.shown(online.options["scene"]) : online.options[option.id] ?? ""
      let pick = Binding(get: { value }, set: { v in model.runOnline { try await online.option(option.id, v) } })
      if option.id == "scene" {
        // the Scene's plate for every player; the host's CHANGE opens the picker, never
        // on a house pitch (2.1.2, the web's lobby)
        Text(option.label).labelStyle().accessibilityHidden(true)
        SceneChoice(
          scenery: online.board.scene.scenery, row: option, value: pick,
          canChange: online.isHost && online.houseLevel == nil && !online.pitchFixed)
      } else if option.id == "computer", let form = online.computerRow {
        ComputerRow(model: model, online: online, option: option, form: form).hairlineRow()
      } else {
      FormRow(option.label) { full in
        if !online.isHost {
          Text(option.choices.first { $0[0] == value }?.last ?? "").font(bodyFont(15, .bold))
        } else if option.choices.count <= 4 {
          Segmented(label: option.label, choices: option.choices.map { ($0[0], $0[1]) }, value: pick, full: full)
        } else {
          ChoiceList(label: option.label, choices: option.choices.map { ($0[0], $0[1]) }, value: pick)
        }
      }
      .hairlineRow()
      }
    }
    // About this pitch (2.1, signed-in parts while accounts and `social.pitches` are on;
    // a house pitch has none), near the end as the Lobby board orders it
    if aboutShown {
      Rule()
      PitchPlacePanel(model: model, online: online)
    }
  }

  /// The notes over START (the web's `.lobby-tail`).
  @ViewBuilder private var tail: some View {
    if let line = online.engineLine, line != online.note { Text(line).font(bodyFont(16, .bold)) }
    if !online.note.isEmpty { Text(online.note).font(bodyFont(16, .bold)) }
    if !online.isHost {
      Text("Waiting for \(online.members.first(where: \.host)?.name ?? "the host") to start.").font(bodyFont(15))
    }
  }
  /// About this pitch shows (and with it Who can find it and FOLLOW).
  private var aboutShown: Bool { model.account.isOn && model.socialOn(.pitches) && online.houseLevel == nil }
  /// A team (the web's lobby.js section.team): its label a band of its colour with the
  /// count, the side's name, its people and bots in throwing order, JOIN and the host's
  /// ADD BOT at its foot. No box: the hairline between the teams is the lobby's.
  private func team(_ side: String) -> some View {
    // the team in throwing order: its people and its computer seats (engine 0.17)
    let players = online.players(side)
    let other = side == "A" ? "B" : "A"
    let full = players.count >= online.teamMax
    return VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .firstTextBaseline) {
        Text("Team \(side)").font(displayFont(22, relativeTo: .title3))
        Spacer(minLength: 4)
        Text(SeatWords.count(players.count, of: online.teamMax)).font(bodyFont(14, .heavy, relativeTo: .subheadline))
      }
      .foregroundStyle(Color(side == "A" ? skin.onTeamA : skin.onTeamB))
      .padding(.horizontal, 10).padding(.vertical, 4)
      .background(Color(side == "A" ? skin.teamA : skin.teamB), in: RoundedRectangle(cornerRadius: 4))
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isHeader)
      if players.count > 1 {
        // a side of several plays under a team name, the host's to pick (a side of one
        // plays under its player's name)
        VStack(alignment: .leading, spacing: 2) {
          Text(NameWords.playsAs).labelStyle()
          if let row = online.teamRow(side) {
            NameRowView(row: row, size: 22)
          } else {
            Text(online.teamNames[side] ?? "Team \(side)").font(displayFont(22, relativeTo: .title3))
          }
        }
      }
      ForEach(Array(players.enumerated()), id: \.element.id) { i, entry in
        switch entry {
        case .member(let m): row(m)
        case .seat(let seat):
          SeatRow(
            model: model, online: online, seat: seat, other: other,
            otherFull: online.players(other).count >= online.teamMax, top: i > 0,
            open: namesOpen ? { player = .bot(id: seat.id, level: seat.shownLevel, team: seat.side) } : nil)
        }
      }
      if online.kidPitch, players.contains(where: { $0.seat != nil }) {
        Text(SeatWords.kidNote).helperText()
      }
      if players.isEmpty {
        Text(SeatWords.emptySide(otherHasPlayers: !online.players(other).isEmpty))
          .font(bodyFont(14)).foregroundStyle(Color.woodMuted).fixedSize(horizontal: false, vertical: true)
      }
      if !players.contains(where: { $0.member?.you == true }) {
        Button("JOIN \(side)") {
          profile()
          model.runOnline { try await online.team(side) }
        }
        .buttonStyle(WoodButton())
        .disabled(full)
      }
      if online.isHost {
        // the host's: a bot last in this team's order, at Club (a house pitch's at its level)
        Button(SeatWords.add) { model.runOnline { try await online.addComputer(side, level: online.houseLevel ?? "club") } }
          .buttonStyle(WoodButton())
          .disabled(full)
          .accessibilityLabel(SeatWords.addLabel(side))
      }
    }
  }
  /// Names open their sheets while the pitches part is on (the web's `this.pitches`).
  private var namesOpen: Bool { model.account.isOn && model.socialOn(.pitches) }
  private func memberName(_ m: PitchMember) -> some View {
    HStack(spacing: 6) {
      // a name wraps between its words rather than being cut; a button opening the
      // player's sheet (the Player board)
      let name = Text(m.name).font(bodyFont(16, .semibold)).lineLimit(2).minimumScaleFactor(0.7)
        .fixedSize(horizontal: false, vertical: true)
      if namesOpen {
        PlayerNameButton(name: m.name, open: { player = .of(m) }) { name }
      } else {
        name
      }
      if m.card != nil { Text("✓").font(bodyFont(14, .bold)).accessibilityLabel(PlayingNow.signedIn) }
    }
  }
  @ViewBuilder private func memberTags(_ m: PitchMember) -> some View {
    if m.you || m.host {
      HStack(spacing: 6) {
        if m.you { Text("YOU").modifier(Tag(you: true)) }
        if m.host { Text("HOST").modifier(Tag()) }
      }
      .fixedSize()
    }
  }
  private func row(_ m: PitchMember) -> some View {
    // the name and its tags on one line, what else is known under it in the muted
    // colour (the web's .member wraps the same way), so a row fits a team's column
    // (3.0, web #403) with faces on, the avatar stands before the name in place of the
    // "<Scene> king" words
    let face = online.faceOf(m.id)
    let words = (m.card.map { card in
      [face == nil ? Art.avatarName(card.king) : nil, card.country.isEmpty ? nil : card.country].compactMap { $0 }
    } ?? []) + (m.throwLevel.map { ["\(ThrowChoice.name($0)) throw"] } ?? []) + (m.connected ? [] : ["Away"])
    let who = HStack(alignment: .center, spacing: 6) {
      Image(systemName: m.connected ? "circle.fill" : "circle").font(.caption2)
        .accessibilityLabel(m.connected ? "Connected" : "Away")
      if let face {
        // a card's avatar, or a guest's grey mark (3.0, the web's faceImg)
        FacePicture(face: face, size: 24)
      } else if let card = m.card, !card.king.isEmpty {
        // a signed-in player's card (2.1, revision 3; the web's lobby.js memberRow)
        AvatarPicture(king: card.king, size: 24).accessibilityHidden(true)
      }
      VStack(alignment: .leading, spacing: 0) {
        // in a team's narrow column the tags go under the name
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 6) {
            memberName(m)
            memberTags(m)
          }
          VStack(alignment: .leading, spacing: 2) {
            memberName(m)
            memberTags(m)
          }
        }
        if !words.isEmpty {
          // the web's roster words: "Easy throw" (Standard shows nothing), the king, the country
          Text(words.joined(separator: " · ")).font(bodyFont(14, .bold)).foregroundStyle(Color.woodMuted)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      // a lobby holler on its sender's row, for four seconds (the Hollers board)
      if let said = online.lobbyHoller(m.id) {
        Spacer(minLength: 4)
        LobbyHollerTag(text: said, name: m.name)
      }
    }
    // nobody is taken off a house pitch (Jamie, 2026-12-08; PROTOCOL.md 4b)
    let takesOff = online.isHost && !online.observing && !m.you && online.houseLevel == nil
    // the host's: take a member off this pitch (the pitch protocol's revision 2, `kick`),
    // asked first (the web's lobby)
    let takeOff = QuietButton(TrustWords.takeOffButton) { takingOff = m }
      .accessibilityLabel(TrustWords.takeOffLabel(m.name))
    return Group {
      if takesOff {
        // beside the name where the whole name fits, else under it (a team's narrow
        // column: Codex on #213), so a name is never cut
        ViewThatFits(in: .horizontal) {
          HStack(alignment: .center, spacing: 6) {
            who
            Spacer(minLength: 4)
            takeOff
          }
          VStack(alignment: .leading, spacing: 2) {
            who
            takeOff
          }
        }
      } else {
        who
      }
    }
    .frame(minHeight: 28)
    .confirmationDialog(
      TrustWords.takeOffQuestion, isPresented: Binding(get: { takingOff?.id == m.id }, set: { if !$0 { takingOff = nil } }),
      titleVisibility: .visible
    ) {
      Button(TrustWords.takeOffButton, role: .destructive) {
        online.takeOff(m.id)
        takingOff = nil
      }
      Button(TrustWords.cancel, role: .cancel) { takingOff = nil }
    } message: {
      Text(TrustWords.takeOffDetail(m.name))
    }
  }
  /// The device's name (Settings), as the room knows it.
  private func profile() {
    model.perform { try online.profile(name: model.name) }
  }
}

/// A computer seat's row in the lobby (engine 0.17; the web's lobby.js seatRow and
/// docs/SYSTEM.md "Computer seats"). The host's: under a hairline, the name and
/// " · computer", the level as a segmented bar (Kid, as a word, on a 1.13 Kid pitch a 2.0
/// host made), then up
/// and down in the team's order, across to the other team, and REMOVE quiet at the right.
/// Everyone else's: one line, "Bold Birch · computer · Pro". Either way one group to
/// VoiceOver, "Bold Birch, computer, Pro, 2 of 3 in Team A".
struct SeatRow: View {
  let model: GameModel, online: OnlinePitch, seat: LobbySeat, other: String, otherFull: Bool
  /// A hairline over it, but as its team's first row (the web's `.seat-host`).
  var top = true
  /// The bot's name opens its sheet (the Player board), where names do.
  var open: (() -> Void)? = nil
  var body: some View {
    if online.isHost {
      VStack(alignment: .leading, spacing: 6) {
        if top { Rule() }
        HStack(spacing: 0) {
          face
          name(Text(seat.name).font(bodyFont(16, .bold)))
          Text(SeatWords.computerTag(seat.name)).font(bodyFont(14, .bold)).foregroundStyle(Color.woodMuted)
        }
        .fixedSize(horizontal: false, vertical: true)
        if seat.shownLevel == "kid" || online.houseLevel != nil {
          // a 1.13 Kid pitch's seat, or a house pitch's, whose bots stay at its level
          Text(SeatWords.level(seat.shownLevel)).font(bodyFont(15, .bold)).frame(minHeight: TW.touch)
        } else {
          Segmented(
            label: SeatWords.levelLabel(seat.name),
            choices: SeatWords.seatLevels.map { ($0, SeatWords.level($0)) },
            value: Binding(
              get: { seat.level },
              set: { v in model.runOnline { try await online.seatLevel(seat.id, v) } }))
        }
        HStack(spacing: 8) {
          move("↑", SeatWords.upLabel(seat.name), off: seat.first, .up)
          move("↓", SeatWords.downLabel(seat.name), off: seat.last, .down)
          Button(SeatWords.across(other)) { run(.across(other)) }
            .buttonStyle(WoodButton()).disabled(otherFull)
            .accessibilityLabel(SeatWords.acrossLabel(seat.name, to: other))
          Spacer(minLength: 4)
          QuietButton(SeatWords.remove) { model.runOnline { try await online.removeSeat(seat) } }
            .accessibilityLabel(SeatWords.removeLabel(seat.name))
        }
      }
      .padding(.vertical, 4)
      .accessibilityElement(children: .contain)
      .accessibilityLabel(seat.spoken)
    } else if open != nil {
      // "Bold Birch · bot · Pro" with the name a button
      HStack(spacing: 0) {
        face
        name(Text(seat.name).font(bodyFont(16, .semibold)))
        Text(SeatWords.line(seat.name, seat.shownLevel).dropFirst(seat.name.count)).font(bodyFont(16, .semibold))
      }
      .fixedSize(horizontal: false, vertical: true)
      .frame(minHeight: 28, alignment: .leading)
    } else {
      HStack(spacing: 0) {
        face
        Text(SeatWords.line(seat.name, seat.shownLevel)).font(bodyFont(16, .semibold))
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(minHeight: 28, alignment: .leading)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(seat.spoken)
    }
  }
  /// The bot's level avatar before its name (3.0, web #403), while faces are on.
  @ViewBuilder private var face: some View {
    if let f = online.faceOf(seat.id, level: seat.shownLevel) { FacePicture(face: f, size: 24).padding(.trailing, 6) }
  }
  @ViewBuilder private func name(_ text: Text) -> some View {
    if let open {
      PlayerNameButton(name: seat.name, open: open) { text }
    } else {
      text
    }
  }
  private func move(_ title: String, _ label: String, off: Bool, _ change: SeatWords.Change) -> some View {
    Button { run(change) } label: { Text(title).frame(minWidth: TW.touch - 28) }
      .buttonStyle(WoodButton()).disabled(off)
      .accessibilityLabel(label)
  }
  private func run(_ change: SeatWords.Change) {
    model.runOnline { try await online.moveSeat(seat, change) }
  }
}

/// The Computer row beside computer seats (the web's lobby.js computerRow): "An empty side
/// plays as" with the engine's levels while a side has nobody and no seat. Since engine 2.1
/// there is no "Kid match" switch (Jamie, 2026-12-09: Kid mode is gone from Throwing
/// Wood). A 1.13 pitch a 2.0 host made a Kid match is still shown so, read only (SeatRow,
/// `SeatWords.kidNote`), and plays as its host set it.
struct ComputerRow: View {
  let model: GameModel, online: OnlinePitch, option: MatchOption, form: SeatWords.ComputerRow
  var body: some View {
    let label = SeatWords.label(form)
    let value = online.options["computer"] ?? ""
    FormRow(label) { full in
      if online.isHost {
        Segmented(
          label: label, choices: option.choices.map { ($0[0], $0[1]) },
          value: Binding(get: { value }, set: { v in model.runOnline { try await online.option("computer", v) } }),
          full: full)
      } else {
        // a 1.13 Kid pitch's "kid" is no longer a choice the row lists: its word, read only
        Text(option.choices.first { $0[0] == value }?.last ?? (value == "kid" ? SeatWords.level("kid") : ""))
          .font(bodyFont(15, .bold))
      }
    }
  }
}

/// The host's START, go, in the lobby card's pinned button row.
struct LobbyStart: View {
  let model: GameModel, online: OnlinePitch
  var body: some View {
    Button {
      model.perform { try online.profile(name: model.name) }
      model.runOnline {
        // the start on this host's clock with its UTC offset (MatchClock): every member
        // stamps its actions on it
        try await online.start(seed: Int.random(in: 0..<2_147_483_648), at: MatchClock.start().json)
      }
    } label: {
      Text("START").frame(minWidth: 110)
    }
    .buttonStyle(WoodButton(accent: true)).disabled(!online.canStart)
  }
}

/// Five or more choices (the system's "Picker": the lobby's Kubbs): a plain button
/// showing the value, which opens the list on a card; the chosen row inverted.
struct ChoiceList: View {
  let label: String
  let choices: [(value: String, text: String)]
  @Binding var value: String
  @State private var open = false
  var body: some View {
    Button {
      open = true
    } label: {
      HStack(spacing: 6) {
        Text(choices.first { $0.value == value }?.text ?? value)
        Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold))
      }
    }
    .buttonStyle(WoodButton())
    .accessibilityLabel(label)
    .accessibilityValue(choices.first { $0.value == value }?.text ?? value)
    .sheet(isPresented: $open) {
      VStack(alignment: .leading, spacing: 8) {
        Text(label).cardTitle(28)
        ForEach(Array(choices.enumerated()), id: \.offset) { i, c in
          let on = c.value == value
          Button {
            value = c.value
            open = false
          } label: {
            Text(c.text).font(bodyFont(17, .bold)).foregroundStyle(on ? Color.woodPaper : Color.woodInk)
              .frame(maxWidth: .infinity, minHeight: TW.touch, alignment: .leading).padding(.horizontal, 14)
              .background(on ? Color.woodInk : Color.woodField, in: RoundedRectangle(cornerRadius: TW.controlRadius))
              .overlay(RoundedRectangle(cornerRadius: TW.controlRadius).strokeBorder(Color.woodInk, lineWidth: TW.chipLine))
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel(c.text)
          .accessibilityValue(SegmentWords.value(index: i, count: choices.count, selected: on))
        }
      }
      .padding(TW.cardPadding)
      .frame(maxHeight: .infinity, alignment: .top)
      .presentationDetents([.medium, .large])
      .presentationBackground(Color.woodPaper)
    }
  }
}

struct VersionNotice: View {
  let version: OnlinePitch.VersionCard, watch: () -> Void
  /// UPDATE's action, where the app is the one behind (nil in a review picture).
  var update: (() -> Void)? = nil
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(VersionWords.cardTitle(newer: version == .newer)).cardTitle()
      Text(VersionWords.cardText(newer: version == .newer)).fixedSize(horizontal: false, vertical: true)
      HStack(spacing: 12) {
        Spacer(minLength: 0)
        if version == .newer, let update {
          // this app is the one behind: UPDATE, and WATCH meanwhile
          Button("WATCH", action: watch).buttonStyle(WoodButton())
          Button(UpdateWords.button, action: update).buttonStyle(WoodButton(accent: true))
            .accessibilityHint(UpdateWords.hint)
        } else {
          Button("WATCH", action: watch).buttonStyle(WoodButton(accent: true))
        }
      }
    }.frame(maxWidth: 340).padding(TW.cardPadding).modifier(CardFace()).padding(20)
  }
}

/// The pitch menu (the 1.0 design, as the match menu): the two by two grid of plain
/// buttons, this match's Raising, BACK TO THE MATCH as go and HOME quiet (no RESIGN
/// online), the version at the foot.
struct OnlineMenu: View {
  let model: GameModel, online: OnlinePitch
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.screenGeometry) private var screen
  var body: some View {
    let footInRows = FootInRows.at(type, wide: screen.wide)
    CardScreen(width: 400) {
      VStack(alignment: .leading, spacing: TW.rowGap) {
        Text("Pitch menu").cardTitle()
        MenuGrid(model: model)
        // this match's own (the menu's Raising); the device's are in Settings
        RaisingSetting(model: model)
        if footInRows { VersionFooter(label: online.board.versionLabel) }
      }
    } buttons: {
      VStack(alignment: .leading, spacing: 8) {
        let back = Button { model.screen = .match } label: {
          Text("BACK TO THE MATCH").lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
        }.buttonStyle(WoodButton(accent: true))
        if screen.wide {
          // on its side a phone is about 390 pt tall: HOME quiet beside the go, last in
          // its row, so the rows above are shown whole (as the match menu's)
          HStack(spacing: 12) {
            QuietButton("HOME", action: model.home)
            Spacer(minLength: 0)
            back.frame(maxWidth: 220)
          }
        } else {
          back
          QuietButton("HOME", action: model.home)
        }
        if !footInRows { VersionFooter(label: online.board.versionLabel) }
      }
    }
  }
}

/// The card an observer sees between matches, in place of the lobby (the web's
/// src/ui/watching.js, its words): who is on each team, who is watching, and the ways
/// on. No name, no team buttons, no options, no START: it watches. Tonight's score and
/// THIS PITCH'S GAMES (2.1.2), whose REPLAY is the web's replay in a Safari sheet.
struct WatchCard: View {
  let model: GameModel, online: OnlinePitch
  var body: some View {
    let players = online.members.filter { $0.side != nil }
    let host = online.members.first(where: \.host)
    Text("PITCH \(online.link.code)").labelStyle()
    Text("Watching").cardTitle()
    TonightLine(online: online)
    Text(
      players.isEmpty
        ? "Nobody has picked a side yet."
        : host.map { "Waiting for \($0.name) to start the match." } ?? "Waiting for the host to start the match."
    ).font(.subheadline)
    // a row a team, then the watchers, hairlines between them (2.1.2 "Fewer boxes");
    // members by their names and a bot by its own (the web's watching.js, #332)
    ForEach(["A", "B"], id: \.self) { side in
      let names = online.players(side).map { entry in
        switch entry {
        case .member(let m): m.name
        case .seat(let seat): seat.name
        }
      }
      if online.facesOn {
        // (3.0, web #403) each name with its face
        let faced = online.players(side).map { entry in
          switch entry {
          case .member(let m): (id: m.id, name: m.name, face: online.faceOf(m.id))
          case .seat(let seat): (id: seat.id, name: seat.name, face: online.faceOf(seat.id, level: seat.level))
          }
        }
        VStack(alignment: .leading, spacing: 4) {
          Text("Team \(side)").font(.headline)
          if faced.isEmpty { Text("nobody yet") } else { FacedNames(names: faced) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hairlineRow()
      } else {
        (Text("Team \(side)  ").font(.headline) + Text(names.isEmpty ? "nobody yet" : names.joined(separator: ", ")))
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
          .hairlineRow()
      }
    }
    let watching = online.members.filter { $0.side == nil }
    if online.facesOn {
      VStack(alignment: .leading, spacing: 4) {
        Text("Watching").font(.headline)
        if watching.isEmpty {
          Text(LobbyWords.noneWatching)
        } else {
          FacedNames(names: watching.map { (id: $0.id, name: $0.name + ($0.you ? " (you)" : ""), face: online.faceOf($0.id)) })
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .hairlineRow()
    } else {
      (Text("Watching  ").font(.headline)
        + Text(
          watching.isEmpty
            ? LobbyWords.noneWatching
            : watching.map { $0.name + ($0.you ? " (you)" : "") }.joined(separator: ", ")))
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .hairlineRow()
    }
    PitchGamesButton(online: online)
    if let reason = online.engineLine, reason != online.note { Text(reason).font(.callout.bold()) }
    if !online.note.isEmpty { Text(online.note).font(.callout.bold()) }
    Button("JOIN THIS PITCH") { model.enter(online.link.observing(false), create: false) }
      .buttonStyle(WoodButton(accent: true))
  }
}

/// The lobby's four hollers between games (the Hollers board's frame 6; the web's
/// lobby.js .lobby-hollers): one tap sends it, and it shows on this player's row.
struct LobbyHollers: View {
  let online: OnlinePitch
  var body: some View {
    // the four in one row, as the board draws them, where each keeps its words on one
    // line; two by two where narrow (a 16e upright), never a word broken over two lines
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 124), spacing: 8)], spacing: 8) {
      ForEach(Holler.lobby, id: \.self) { w in
        HollerItemButton(piece: .phrase(w), fill: true) { online.shout(.phrase(w)) }
      }
    }
    .padding(.vertical, 4)
    .accessibilityElement(children: .contain)
    .accessibilityLabel(HollerWords.buttonLabel)
    .accessibilityIdentifier("lobby-hollers")
  }
}

/// A lobby holler on its sender's row: display capitals on marigold, an ink line.
struct LobbyHollerTag: View {
  let text: String, name: String
  var body: some View {
    Text(text).font(displayFont(15, relativeTo: .subheadline)).foregroundStyle(Color.woodOnGold)
      .lineLimit(1).fixedSize()
      .padding(.horizontal, 6).padding(.vertical, 1)
      .background(Color.woodGold, in: RoundedRectangle(cornerRadius: 4))
      .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.woodInk, lineWidth: TW.chipLine))
      .transition(.scale(scale: 0.6).combined(with: .opacity))
      .accessibilityLabel("\(name): \(text.capitalized)")
      .accessibilityIdentifier("lobby-holler")
  }
}

extension LobbyCard {
  /// MUTE HOLLERS on a person's sheet: never a bot's or this device's own, and only
  /// while hollers show here (the web's pitch.js `mute`).
  func muteHollers(_ who: PlayerWho) -> MuteHollers? {
    if case .bot = who { return nil }
    guard who.id != online.pitch.you, online.hollerShown, model.holler != nil else { return nil }
    return MuteHollers(on: online.isMuted(who.id)) { [online] on in online.mute(who.id, on) }
  }
}
