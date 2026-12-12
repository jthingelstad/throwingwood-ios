import KubbPitch
import KubbRenderer
import SwiftUI

/// The lobby on a pitch link (Throwing Wood 3.0 polish, the Lobby board; the web's
/// src/ui/lobby.js). The head is the pitch: its scene's picture (which opens the pitch's
/// card), its name (else its tag; a Quick Pitch's "Quick Pitch"), one line of facts
/// ("Beach · Nearby · PIN"), the owner's CHANGE SCENE between games, its tag with COPY and
/// SHARE. Then you, with your throw; the two teams, one 44 pt line a player (face, name,
/// throw), JOIN and ADD BOT under each; who is watching on one line; the hollers; "This
/// game", the options folded into one line (the host's OPTIONS opens them; a wide window
/// shows them open). BACK and PLAY are OnlineCards' foot. A face or name opens that
/// player's sheet (LobbySheets.swift).
struct LobbyCard: View {
  let model: GameModel, online: OnlinePitch
  /// A window at least 1100 by 600: the card is the lobby's own `ColumnsCard`, with these
  /// buttons at its foot (OnlineCards' row); else its rows go in OnlineCards' card.
  var columnsButtons: AnyView? = nil

  enum Sheet: Identifiable {
    case person(PlayerWho, side: String?)
    case bot(LobbySeat)
    case watchers, options, share, pitchCard
    case addBot(String)
    case level(LobbySeat)
    var id: String {
      switch self {
      case .person(let w, _): "person-\(w.id)"
      case .bot(let s): "bot-\(s.id)"
      case .watchers: "watchers"
      case .options: "options"
      case .share: "share"
      case .pitchCard: "card"
      case .addBot(let side): "add-\(side)"
      case .level(let s): "level-\(s.id)"
      }
    }
  }
  @State private var sheet: Sheet?
  /// The member the host is asked about taking off this pitch.
  @State private var kicking: PitchMember?
  /// The owner's scene picker is up.
  @State private var picking = false
  /// The pitch's record (API.md "The pitch record"): its mode, PIN, Quick Pitch, owner.
  @State private var record: PitchRecord?
  /// The level ADD BOT ticks: the last one picked.
  @State private var botPick = "club"

  var body: some View {
    Group {
      if let buttons = columnsButtons {
        // the web's `.lobby-cols`: the pitch and its teams at the left; this game, its
        // options and the pitch's games at the right; the notes across the foot over PLAY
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
    .sheet(item: $sheet) { s in sheetView(s) }
    .fullScreenCover(isPresented: $picking) {
      if let row = sceneRow {
        PickAScene(scenery: online.board.scene.scenery, row: row, value: online.lobbyScene, go: { _ in SceneWords.done }) {
          picked in
          picking = false
          if let picked, picked != online.lobbyScene { Task { await setScene(picked, row: row) } }
        }
      }
    }
    .confirmationDialog(
      kicking.map { LobbyWords.removeQuestion($0.name) } ?? "",
      isPresented: Binding(get: { kicking != nil }, set: { if !$0 { kicking = nil } }),
      titleVisibility: .visible
    ) {
      Button(LobbyWords.remove, role: .destructive) {
        if let m = kicking { online.takeOff(m.id) }
        kicking = nil
      }
      Button(LobbyWords.cancel, role: .cancel) { kicking = nil }
    } message: {
      Text(kicking.map { LobbyWords.removeDetail($0.name) } ?? "")
    }
    // each change the host makes to a seat is said once (SeatWords.says)
    .onChange(of: online.seatNews?.count) {
      if let text = online.seatNews?.text { AccessibilityNotification.Announcement(text).post() }
    }
    .task(id: model.account.signedIn) { await loadRecord() }
    .onAppear(perform: review)
  }

  // MARK: the head

  /// The pitches part is on: names open their sheets, guests are marked, the record is read.
  private var namesOpen: Bool { model.account.isOn && model.socialOn(.pitches) }
  private var quick: Bool { online.houseLevel == nil && record?.quick == true }
  private var title: String? { quick ? LobbyWords.quick : online.pitchTitle }
  /// The tag under the name: none for a Quick Pitch, nor where the tag is the title.
  private var tagRow: String? { quick || online.pitchName == nil ? nil : online.pitchTag }
  /// The pitch's card opens from the picture while it has a lasting record.
  private var hasCard: Bool { namesOpen && record != nil && !quick && record?.faded == nil }
  /// This account made the pitch: its CHANGE SCENE, between games.
  private var owner: Bool {
    guard let r = record, model.account.signedIn || reviewing else { return false }
    return r.mine && !r.quick && r.faded == nil && r.made != nil && r.scene != nil && sceneRow != nil
  }
  private var sceneRow: MatchOption? {
    online.optionRows.first { $0.id == "scene" }
      ?? model.pitch?.options.cardRows([:]).first { $0.id == "scene" }
  }

  @ViewBuilder private var head: some View {
    HStack(alignment: .top, spacing: 12) {
      Button { sheet = .pitchCard } label: {
        ScenePostcard(scenery: online.board.scene.scenery, id: online.lobbyScene)
          .frame(width: 72, height: 52)
          .clipShape(RoundedRectangle(cornerRadius: 4))
          .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.woodInk, lineWidth: TW.chipLine))
      }
      .buttonStyle(.plain)
      .disabled(!hasCard)
      .accessibilityLabel(LobbyWords.pitchCardLabel)
      .accessibilityIdentifier("lobby-pic")
      VStack(alignment: .leading, spacing: 2) {
        if let title {
          Text(title).font(displayFont(30, relativeTo: .title)).foregroundStyle(Color.woodInk)
            .lineLimit(2).minimumScaleFactor(0.6)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("lobby-pitch-name")
        }
        facts
        if owner {
          QuietButton(LobbyWords.changeScene) { picking = true }
            .padding(.leading, -8)
            .accessibilityLabel(SceneWords.changeScene(online.lobbySceneName))
            .accessibilityIdentifier("lobby-scene-change")
        }
      }
      Spacer(minLength: 4)
      if tagRow == nil { shareButton }
    }
    if let tag = tagRow {
      HStack(spacing: 8) {
        TagLine(tag: tag, id: "lobby-pitch-tag", chip: true)
        Spacer(minLength: 4)
        shareButton
      }
    }
    if quick, !model.account.signedIn {
      Text(LobbyWords.quickNote).font(bodyFont(15)).foregroundStyle(Color.woodMuted)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("lobby-quick-note")
    }
  }

  private var facts: some View {
    let house = online.houseLevel
    let mode: PitchVisibility? = house != nil ? nil : (record?.mode ?? (online.isOpen ? .open : .invite))
    let f = LobbyWords.headFacts(
      scene: online.lobbySceneName, mode: mode,
      pin: house == nil && !quick && (record?.pin == true || online.pinOn), quick: quick, house: house)
    return HStack(spacing: 0) {
      Text(f.words)
      if f.pin {
        Text(" · ")
        Image(systemName: "lock.fill").font(.system(size: 12, weight: .bold)).accessibilityHidden(true)
        Text(" " + LobbyWords.pin)
      }
    }
    .font(bodyFont(15, relativeTo: .subheadline)).foregroundStyle(Color.woodInk)
    .lineLimit(2).minimumScaleFactor(0.8)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("lobby-head-line")
  }

  private var shareButton: some View {
    Button(LobbyWords.share) { sheet = .share }
      .buttonStyle(WoodButton(side: 14))
      .fixedSize()
      .accessibilityIdentifier("lobby-share")
  }

  // MARK: you

  private var you: PitchMember? { online.members.first(where: \.you) }
  private var mySide: String? { you?.side }

  private var youRow: some View {
    let guest = namesOpen && model.profileName == nil
    return HStack(spacing: 12) {
      FacePicture(face: online.faceOf(you?.id) ?? .guest, size: 44)
      VStack(alignment: .leading, spacing: 0) {
        Text(LobbyWords.you).labelStyle().foregroundStyle(Color.woodMuted)
        (Text(you?.name ?? model.playedName).font(bodyFont(17, .bold)).foregroundStyle(Color.woodInk)
          + Text(guest ? " · \(LobbyWords.guest)" : "").font(bodyFont(15)).foregroundStyle(Color.woodMuted))
          .lineLimit(3).fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("lobby-you-name")
        // a guest's name changes only in Settings (YouName's rule): SETTINGS under it,
        // drawn as the tag's COPY so the row keeps its width on a small phone
        if guest {
          Button(action: model.openSettings) {
            Text(YouRowWords.settings).font(displayFont(16, relativeTo: .subheadline))
              .underline(true, color: .woodInk).foregroundStyle(Color.woodInk)
              .lineLimit(1).fixedSize()
              .frame(minWidth: TW.touch, minHeight: TW.touch, alignment: .leading).contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityHint("Change your name in Settings")
          .accessibilityIdentifier("you-settings")
        }
        if let said = you.flatMap({ online.lobbyHoller($0.id) }) {
          LobbyHollerTag(text: said, name: you?.name ?? "")
        }
      }
      Spacer(minLength: 4)
      // the person's throw (engine 1.3), where the lobby's engine has one: told to the
      // pitch at once (`me.throw`) and shown on their row
      if you?.throwLevel != nil {
        Segmented(
          label: BackyardWords.yourThrow,
          choices: ThrowChoice.choices.map { ($0.id, LobbyWords.throwShort($0.id)) },
          value: Binding(get: { model.throwLevel }, set: { model.throwLevel = $0 }))
          .frame(width: 168)
          .accessibilityIdentifier("lobby-opt-throw")
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("lobby-you")
  }

  // MARK: the teams

  private func team(_ side: String) -> some View {
    let players = online.players(side)
    let other = side == "A" ? "B" : "A"
    let full = players.count >= online.teamMax
    return TeamBox(side: side, title: "Team \(side)", count: "\(players.count) of \(online.teamMax)", id: "team-\(side)") {
      if players.count > 1 {
        // a side of several plays under a team name, the host's to pick
        VStack(alignment: .leading, spacing: 2) {
          Text(NameWords.playsAs).labelStyle().foregroundStyle(Color.woodMuted)
          if let row = online.teamRow(side) {
            NameRowView(row: row, size: 20)
          } else {
            Text(online.teamNames[side] ?? "Team \(side)").font(displayFont(20, relativeTo: .headline))
          }
        }
        .padding(.vertical, 6)
        .accessibilityIdentifier("team-\(side)-name-box")
      }
      ForEach(Array(players.enumerated()), id: \.element.id) { i, entry in
        let first = i == 0 && players.count <= 1
        switch entry {
        case .member(let m): memberRow(m, side: side, first: first)
        case .seat(let seat): seatRow(seat, first: first)
        }
      }
      if online.kidPitch, players.contains(where: { $0.seat != nil }) {
        Text(SeatWords.kidNote).helperText()
      }
      if players.isEmpty {
        Text(online.players(other).isEmpty ? LobbyWords.nobody : LobbyWords.computerSide)
          .font(bodyFont(15)).foregroundStyle(Color.woodMuted)
          .frame(maxWidth: .infinity, minHeight: TW.touch, alignment: .leading)
          .accessibilityIdentifier("team-\(side)-empty")
      }
      let joins = mySide != side
      let adds = online.isHost && !full
      if joins || adds {
        HStack(spacing: 10) {
          if joins {
            Button {
              model.perform { try online.profile(name: model.name) }
              model.runOnline { try await online.team(side) }
            } label: {
              Text(full ? LobbyWords.full(side) : LobbyWords.join(side)).frame(maxWidth: .infinity)
            }
            .buttonStyle(WoodButton(side: 8))
            .disabled(full)
            .accessibilityIdentifier("join-\(side)")
          }
          if adds {
            Button { addBot(side) } label: { Text(LobbyWords.addBot).frame(maxWidth: .infinity) }
              .buttonStyle(WoodButton(side: 8))
              .accessibilityLabel(LobbyWords.addBotLabel(side))
              .accessibilityIdentifier("add-computer-\(side)")
          }
        }
        .padding(.vertical, 10)
      }
    }
  }

  /// A person's row: face, name (a guest's "· guest"), "host", their throw. Face and name
  /// open their sheet; a lobby holler shows on it for four seconds.
  private func memberRow(_ m: PitchMember, side: String, first: Bool) -> some View {
    // a signed-in player is never a guest, even before their card reaches the pitch
    let guest = namesOpen && m.card == nil && !(m.you && model.account.signedIn)
    return VStack(spacing: 0) {
      if !first { Rule() }
      HStack(spacing: 10) {
        Button { openPerson(m) } label: {
          HStack(spacing: 10) {
            FacePicture(face: online.faceOf(m.id) ?? .guest, size: 30)
            (Text(m.name).font(bodyFont(16, .semibold)).foregroundStyle(Color.woodInk)
              + Text(guest ? " · \(LobbyWords.guest)" : "").font(bodyFont(15)).foregroundStyle(Color.woodMuted))
              .lineLimit(1).minimumScaleFactor(0.7)
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel([m.name, guest ? LobbyWords.guest : nil, m.host ? LobbyWords.host : nil, m.connected ? nil : "not connected"]
          .compactMap { $0 }.joined(separator: ", "))
        .accessibilityIdentifier("player-name")
        Spacer(minLength: 4)
        if let said = online.lobbyHoller(m.id) {
          LobbyHollerTag(text: said, name: m.name)
        } else {
          if m.host {
            Text(LobbyWords.host).font(bodyFont(15)).foregroundStyle(Color.woodMuted)
              .accessibilityIdentifier("member-host")
          }
          if let level = m.throwLevel ?? (you?.throwLevel != nil ? ThrowChoice.standard : nil) {
            Text(LobbyWords.throwShort(level)).font(bodyFont(15)).foregroundStyle(Color.woodMuted)
              .frame(minWidth: 40, alignment: .trailing)
              .accessibilityLabel("\(ThrowChoice.name(level)) throw")
              .accessibilityIdentifier("member-throw")
          }
        }
      }
      .frame(minHeight: 44)
      .opacity(m.connected ? 1 : 0.55)
    }
    .accessibilityElement(children: .contain)
  }

  /// A bot's row: its face and name (both open its sheet), and for the host an underlined
  /// LEVEL, which opens the three levels under its name. A Kid match says Kid.
  private func seatRow(_ seat: LobbySeat, first: Bool) -> some View {
    VStack(spacing: 0) {
      if !first { Rule() }
      HStack(spacing: 10) {
        Button { sheet = .bot(seat) } label: {
          HStack(spacing: 10) {
            FacePicture(face: .bot(level: seat.shownLevel), size: 30)
            Text(seat.name).font(bodyFont(16, .semibold)).foregroundStyle(Color.woodInk).lineLimit(1)
              .minimumScaleFactor(0.7)
            // a generated seat name (a member on an older build) says what it is
            if !SeatWords.saysBot(seat.name) {
              Text("· bot · \(SeatWords.level(seat.level))").font(bodyFont(14)).foregroundStyle(Color.woodMuted)
                .lineLimit(1)
            }
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(seat.spoken)
        .accessibilityIdentifier("player-name")
        Spacer(minLength: 4)
        if seat.shownLevel == "kid" {
          Text(SeatWords.level("kid")).font(bodyFont(15)).foregroundStyle(Color.woodMuted)
        } else if online.isHost, online.houseLevel == nil {
          SeatAct(LobbyWords.level) { sheet = .level(seat) }
            .accessibilityLabel(LobbyWords.levelLabel(seat.name))
            .accessibilityValue(SeatWords.level(seat.level))
            .accessibilityIdentifier("seat-level")
        }
      }
      .frame(minHeight: 44)
    }
    .accessibilityElement(children: .contain)
  }

  @ViewBuilder private var teams: some View {
    team("A")
    team("B")
  }

  // MARK: watching, the hollers, this game

  private var watching: some View {
    let names = online.watchers.map(\.name)
    return VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 8) {
        Button { sheet = .watchers } label: {
          HStack(spacing: 10) {
            Text(LobbyWords.watching).font(bodyFont(16, .bold)).foregroundStyle(Color.woodInk)
            Text(LobbyWords.watchingLine(names)).font(bodyFont(15)).foregroundStyle(Color.woodInk)
              .lineLimit(1).minimumScaleFactor(0.8)
              .accessibilityIdentifier("watchers-names")
            Spacer(minLength: 4)
            if !names.isEmpty {
              Image(systemName: "chevron.right").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.woodInk)
                .accessibilityHidden(true)
            }
          }
          .frame(minHeight: TW.touch)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(names.isEmpty)
        .accessibilityIdentifier("watchers")
        if mySide != nil {
          QuietButton("SIT OUT") { model.runOnline { try await online.team(nil) } }
            .accessibilityIdentifier("sit-out")
        }
      }
      // a watcher's lobby holler, under the line: "Lea Moss: GOOD GAME!"
      ForEach(online.watchers.filter { online.lobbyHoller($0.id) != nil }) { m in
        if let said = online.lobbyHoller(m.id) {
          Text("\(m.name): \(said)").font(bodyFont(15, .semibold)).foregroundStyle(Color.woodInk)
            .accessibilityIdentifier("lobby-holler")
        }
      }
    }
  }

  /// The empty side's level while a side is empty (the "This game" line's last part).
  private var emptyLevel: String? {
    online.computerRow == .empty && online.houseLevel == nil ? online.options["computer"] : nil
  }
  private var gameLine: String {
    let wind = online.optionRows.first { $0.id == "wind" }?.choices.first { $0.first == online.options["wind"] }?.last
    return LobbyWords.gameLine(online.options, wind: wind, computer: emptyLevel)
  }

  private var thisGame: some View {
    HStack(alignment: .center, spacing: 10) {
      Button { sheet = .options } label: {
        VStack(alignment: .leading, spacing: 2) {
          Text(LobbyWords.game).font(bodyFont(16, .bold)).foregroundStyle(Color.woodInk)
          Text(gameLine).font(bodyFont(15)).foregroundStyle(Color.woodInk)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.leading)
            .accessibilityIdentifier("lobby-game-line")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("lobby-game-read")
      if online.isHost {
        Button(LobbyWords.options) { sheet = .options }
          .buttonStyle(WoodButton(side: 14))
          .fixedSize()
          .accessibilityIdentifier("lobby-options-open")
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("lobby-game")
  }

  // MARK: the columns

  /// The pitch and its people (the web's `.lobby-main`).
  @ViewBuilder private var main: some View {
    head
    Rule().padding(.horizontal, -TW.cardPadding)
    youRow
    teams
    watching
    // hollers between games (the Hollers board): never an observer's, nor with Hollers off
    if !online.observing, online.hollersOn, model.holler != nil {
      LobbyHollers(online: online)
    }
  }

  /// This game, its options open on a wide window, the pitch's games (the web's
  /// `.lobby-side`).
  @ViewBuilder private func side(columns: Bool) -> some View {
    if columns {
      Text(LobbyWords.game).font(bodyFont(16, .bold)).foregroundStyle(Color.woodInk)
      LobbyOptions(model: model, online: online)
    } else {
      Rule().padding(.horizontal, -TW.cardPadding)
      thisGame
    }
    TonightLine(online: online)
    PitchGamesButton(online: online, record: record)
  }

  /// The notes over PLAY (the web's `.lobby-tail`).
  @ViewBuilder private var tail: some View {
    if let line = online.engineLine, line != online.note {
      Text(line).font(bodyFont(16, .bold)).fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("lobby-engine")
    }
    if !online.note.isEmpty {
      Text(online.note).font(bodyFont(16, .bold)).fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("lobby-note")
    }
  }

  // MARK: acts

  private func openPerson(_ m: PitchMember) {
    if m.you {
      sheet = .person(PlayerWho.of(m), side: m.side)
      return
    }
    sheet = .person(namesOpen ? PlayerWho.of(m) : .guest(id: m.id, name: m.name, team: m.side), side: m.side)
  }

  /// ADD BOT: the three levels first, one tap seats that bot; a house pitch's bots are at
  /// its level, seated at once.
  private func addBot(_ side: String) {
    if let level = online.houseLevel {
      model.runOnline { try await online.addComputer(side, level: level) }
    } else {
      sheet = .addBot(side)
    }
  }

  @ViewBuilder private func sheetView(_ s: Sheet) -> some View {
    let close = { sheet = nil }
    switch s {
    case .person(let who, let side):
      let host = online.isHost && who.id != online.pitch.you && online.houseLevel == nil
      let other = side == "A" ? "B" : side == "B" ? "A" : nil
      LobbyPersonSheet(
        model: model, who: who, plain: !namesOpen, mute: muteHollers(who),
        move: host ? other.map { to in (to, { model.runOnline { try await online.moveMember(who.id, to: to) } }) } : nil,
        remove: host ? { kicking = online.members.first { $0.id == who.id } } : nil,
        close: close)
    case .bot(let seat):
      LobbyBotSheet(
        seat: seat, host: online.isHost && online.houseLevel == nil,
        setLevel: { v in model.runOnline { try await online.seatLevel(seat.id, v) } },
        remove: { model.runOnline { try await online.removeSeat(seat) } }, close: close)
    case .watchers:
      WatchersSheet(
        kicker: title ?? "",
        rows: online.watchers.map { m in
          (m.id, m.name, namesOpen && m.card == nil, online.faceOf(m.id) ?? .guest)
        },
        open: { id in
          if let m = online.members.first(where: { $0.id == id }) { openPerson(m) }
        }, close: close)
    case .options:
      PickSheet(kicker: title ?? "", title: LobbyWords.game, quiet: LobbyWords.done, id: "lobby-options-sheet") {
        LobbyOptions(model: model, online: online)
      }
    case .share:
      SharePitchSheet(model: model, online: online, close: close)
        .presentationDetents([.medium, .large])
        .presentationBackground(Color.woodPaper)
    case .pitchCard:
      PitchCardSheet(model: model, code: online.link.code) {
        sheet = nil
        // the owner may have changed the scene there: the lobby reads it again
        Task { await loadRecord(ask: true) }
      }
    case .addBot(let side):
      PickSheet(kicker: "Team \(side)", title: LobbyWords.addABot, quiet: LobbyWords.cancel, id: "add-bot") {
        BotRows(value: botPick, id: "add-bot") { v in
          botPick = v
          sheet = nil
          model.runOnline { try await online.addComputer(side, level: v) }
        }
      }
    case .level(let seat):
      PickSheet(kicker: "Team \(seat.side)", title: seat.name, quiet: LobbyWords.cancel, id: "bot-level") {
        BotRows(value: seat.level, id: "bot-level") { v in
          sheet = nil
          model.runOnline { try await online.seatLevel(seat.id, v) }
        }
      }
    }
  }

  /// MUTE HOLLERS on a person's sheet: never a bot's or this device's own, and only
  /// while hollers show here (the web's pitch.js `mute`).
  func muteHollers(_ who: PlayerWho) -> MuteHollers? {
    if case .bot = who { return nil }
    guard who.id != online.pitch.you, online.hollerShown, model.holler != nil else { return nil }
    return MuteHollers(on: online.isMuted(who.id)) { [online] on in online.mute(who.id, on) }
  }

  /// The pitch's record for the head (asked while accounts and pitches are on; never for a
  /// house pitch or as an observer). `ask`: the pitch is asked to read it again too, when
  /// its scene is not the lobby's (the owner changed it on the card).
  private func loadRecord(ask: Bool = false) async {
    #if targetEnvironment(simulator)
      if reviewing { return }
    #endif
    guard namesOpen, online.houseLevel == nil, !online.observing else { return }
    let got = (try? await model.account.api.pitchRecord(code: online.link.code)) ?? nil
    record = got
    if ask, let scene = got?.scene, got?.mine == true, scene != online.lobbyScene { online.askRecord() }
  }

  /// The owner's CHANGE SCENE: the api keeps it, then the pitch is asked to read its
  /// record again; the new scene comes as the pitch's document.
  private func setScene(_ v: String, row: MatchOption) async {
    let name = row.choices.first { $0.first == v }?.last ?? v
    do {
      let got = try await model.account.api.setScene(code: online.link.code, scene: v)
      record = (got.map { $0.code.isEmpty ? record : $0 } ?? record)?.withScene(v)
      online.askRecord()
      online.note = PitchCardWords.sceneChanged(name)
    } catch {
      let notOwner = (error as? PitchError)?.code == "not-owner"
      online.note = notOwner ? PitchCardWords.sceneNotOwner : PitchCardWords.sceneFailed
      if notOwner || (error as? PitchError)?.code == "faded" { record = nil }
    }
  }

  // MARK: the review pictures (simulator only)

  private var reviewing: Bool {
    #if targetEnvironment(simulator)
      ProcessInfo.processInfo.environment["LOBBY_REVIEW"] != nil
    #else
      false
    #endif
  }

  private func review() {
    #if targetEnvironment(simulator)
      let env = ProcessInfo.processInfo.environment
      if env["SHARE_REVIEW"] != nil { sheet = .share }
      if let kind = env["LOBBY_REVIEW"] {
        record = LobbyReview.record
        LobbyReview.seat(online, model: model)
        switch kind {
        case "options": sheet = .options
        case "watchers": sheet = .watchers
        case "player", "guest", "bot":
          Task {
            // the seats come back from the local pitch first
            try? await Task.sleep(for: .seconds(2))
            if kind == "bot", let seat = online.players("A").compactMap(\.seat).first {
              sheet = .bot(seat)
            } else if let m = online.members.first(where: { $0.id == (kind == "guest" ? "rv-a3" : "rv-a2") }) {
              openPerson(m)
            }
          }
        default: break
        }
      }
      // the review pictures' sheets (the Player board), invented players
      if let kind = env["PLAYER_REVIEW"] {
        if env["REVIEW_MUTED"] != nil { online.mute(PlayerWho.review(kind).id, true) }
        sheet = .person(PlayerWho.review(kind), side: "B")
      }
    #endif
  }
}

#if targetEnvironment(simulator)
  /// The Lobby board's pitch with invented players (LOBBY_REVIEW, simulator only): Kelp
  /// Cove, six a side. The people are shown as if they had joined (`reviewLobby`); the bots
  /// are the local pitch server's own seats. Nothing reaches a live server.
  @MainActor enum LobbyReview {
    static let record = PitchRecord.read(
      try? JSONNode.parse(
        ##"{"code":"k7m2q4rstwx3","name":"Kelp Cove","scene":"beach","mode":"nearby","open":true,"pin":true,"##
          + ##""mine":false,"quick":false,"listed":true,"made":1765400000000,"games":27,"regulars":3,"##
          + ##""played":true,"followed":false,"plays":0,"players":[],"tag":"#PK7MPQ2R"}"##))
    private static var seated = false
    static func seat(_ online: OnlinePitch, model: GameModel) {
      let card = { (name: String, king: String) in
        MemberCard(
          name: name, king: king, country: "US", city: "Duluth, MN",
          badges: ["double": BadgeCount(21, 2), "pitchMaker": BadgeCount(3, 2), "winStreak": BadgeCount(3, 1)],
          tag: "#R2DW8KME")
      }
      online.reviewLobby(
        [
          PitchMember(id: "rv-b5", name: "Sunny Pinecone", connected: true, host: false, you: false, side: nil),
          PitchMember(id: "rv-b4", name: "Tom Reyes", connected: true, host: false, you: false, side: nil, card: card("Tom Reyes", "day-king")),
          PitchMember(id: "rv-b3", name: "Lea Moss", connected: true, host: false, you: false, side: nil, card: card("Lea Moss", "snow-king")),
          PitchMember(id: "rv-b2", name: "Ana Quill", connected: true, host: false, you: false, side: "B", throwLevel: "standard", card: card("Ana Quill", "night-king")),
          PitchMember(id: "rv-b1", name: "Jo Berg", connected: true, host: false, you: false, side: "B", throwLevel: "standard", card: card("Jo Berg", "beach-king")),
          PitchMember(id: "rv-a4", name: "Sam Ortiz", connected: true, host: false, you: false, side: "A", throwLevel: "standard", card: card("Sam Ortiz", "day-king")),
          PitchMember(id: "rv-a3", name: "Lucky Birch", connected: true, host: false, you: false, side: "A", throwLevel: "easy"),
          PitchMember(id: "rv-a2", name: "Kai Halvorsen", connected: true, host: false, you: false, side: "A", throwLevel: "hard", card: card("Kai Halvorsen", "snow-king")),
        ], name: "Kelp Cove", tag: "#PK7MPQ2R")
      guard !seated, online.isHost else { return }
      seated = true
      model.runOnline {
        try await online.team("A")
        try await online.addComputer("A", level: "club")
        try await online.addComputer("A", level: "club")
        try await online.addComputer("B", level: "pro")
      }
    }
  }
#endif
