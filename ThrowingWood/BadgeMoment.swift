import KubbEngine
import KubbPitch
import KubbRenderer
import Observation
import SwiftUI

// The badge moment (Throwing Wood 2.1; the plan's "The badge moment at the end of a
// match", Jamie, 2026-12-08), the web's src/ui/badge-moment.js and src/game/badge-flow.js:
// after the winner is shown, each player's card turns over in turn, yours first, and the
// badges this match made new flip in on it, "Triple, Club". Bots sit out. A guest's card
// shows what the match would have given them, faded; on your own, "Sign in to keep these"
// opens the sign-in sheet and keeps the match (a pitch's by claiming its seat, a solo
// match by sending it with the session). One tap skips; the winner card's go is always one
// tap away; a match with nothing new never shows it.
//
// Shown only while versions.json's `social` names `accounts` and `badges`, for a match on an
// engine with badges (2.1 and later), never for a Kid match, a sealed pitch or a watcher.

/// The moment on the screen: its cards (only those with something new) and where it is.
@MainActor @Observable final class BadgeMomentState {
  var cards: [MomentCard]
  var index = 0
  /// What keeping the match said ("Kept. These are yours."), on the card it was kept from.
  var said: String?
  var keeping = false
  /// Which match it is of: a pitch's code and match number, or a solo match's final hash.
  let key: String
  init(cards: [MomentCard], key: String) {
    self.cards = cards
    self.key = key
  }
  var card: MomentCard { cards[index] }
  var last: Bool { index >= cards.count - 1 }
}

extension GameModel {
  /// Badges are shown: both switches on (the web's `socialOn("badges")` and
  /// `socialOn("accounts")`).
  var badgesShown: Bool { socialOn(.accounts) && socialOn(.badges) }

  /// The winner card appeared: work out the moment for the match on it, once a match, and
  /// show it over the card when there is something new. A signed-in player's solo match is
  /// sent with the session first (`POST game`), so it earns Throws and Matches.
  /// A signed-in player's finished online match watches the pitch for them (API.md
  /// "Watching on its own", not a house pitch): alerts are asked for here, never at launch
  /// (iOS shows its question only the first time; after that this just asks for the token).
  func askAlertsAfterMatch() {
    guard let online, account.account != nil, !online.observing, !online.kidPitch, online.houseLevel == nil,
      pitch?.need?.kind == "over"
    else { return }
    Task { await PushAlerts.shared.ask() }
  }

  func startBadgeMoment() {
    guard badgesShown, sealed == nil, pitch?.need?.kid != true, pitch?.need?.kind == "over" else { return }
    if let online {
      startPitchMoment(online)
    } else {
      startSoloMoment()
    }
  }

  private func startSoloMoment() {
    guard let found = save.finishedMatch(), found.complete, Badges.engineHas(found.engine),
      let key = found.finalHash, momentFor != key
    else { return }
    momentFor = key
    let inputs = MomentInputs(
      start: found.start, log: zip(found.actions, found.hashes).map { ($0, Optional($1)) })
    let store = account
    let deviceName = name
    let names = pitch?.names
    Task { @MainActor [weak self] in
      let signedIn = store.account != nil
      var mine: MyBadges?
      if signedIn {
        mine = try? await BadgeCalls(send: store.api.sendCall).mine()
        // the match with the session, before the moment: the api counts it for the account
        await Self.sendSoloMatch(found, through: store.api)
        await store.cards.renew()  // the next join carries the new counts
      }
      let shown = names.map { $0.valid(.player, deviceName).ok } == true ? deviceName : (found.name ?? deviceName)
      let seat = MomentSeat(
        name: shown, king: store.account?.card?.king, adorn: mine?.adornment ?? 0, me: true,
        guest: mine == nil, known: mine?.known ?? [:])
      let cards = await Self.work(
        engine: found.engine, app: GameModel.version, inputs: inputs, where: "device", players: [seat])
      // still this match's winner card: not a rematch started meanwhile
      guard let self, self.momentFor == key, self.screen == .match, self.online == nil,
        self.pitch?.need?.kind == "over", self.save.finishedMatch()?.finalHash == key
      else { return }
      self.show(cards, key: key)
    }
  }

  private func startPitchMoment(_ online: OnlinePitch) {
    let controller = online.controller
    guard !online.observing, !online.kidPitch, let n = controller.head?.n,
      Badges.engineHas(controller.engine.engineVersion)
    else { return }
    let key = "\(online.link.code)#\(n)"
    guard momentFor != key else { return }
    momentFor = key
    let code = online.link.code
    let engine = controller.engine.engineVersion
    let store = account
    Task { @MainActor [weak self] in
      // the winner card can show before the pitch confirms the last action (a slow
      // connection): wait for it, up to 20 seconds, while this match is still on the screen
      var ready = controller.finishedInputs
      for _ in 0..<20 where ready == nil {
        try? await Task.sleep(for: .seconds(1))
        guard let self, self.online?.controller === controller, controller.head?.n == n else { return }
        ready = controller.finishedInputs
      }
      guard var inputs = ready else { return }
      // a best-of series with this match in it (a 2.0 host's best of; the facts keep it, no badge reads it since engine 2.1.2)
      let doc = try? JSONNode.parse(controller.pitch.document)
      inputs.series = Badges.momentSeries(doc?["series"], n: n, win: self?.pitch?.need?.winner?.winner)
      let you = controller.pitch.you
      let members = controller.pitch.members
      let players = controller.match?["players"]
      let mine = store.account == nil ? nil : try? await BadgeCalls(send: store.api.sendCall).mine()
      var seats: [MomentSeat] = []
      for side in ["A", "B"] {
        for (i, p) in (players?[side]?.items ?? []).enumerated() {
          guard p["cpu"]?.bool != true, let id = p["id"]?.string else { continue }
          let me = id == you
          let card = members.first { $0["id"]?.string == id }?["card"]
          let hasCard = card?.kind == .object
          seats.append(
            MomentSeat(
              side: side, seat: i + 1, name: card?["name"]?.string ?? p["name"]?.string ?? "",
              king: card?["king"]?.string ?? (me ? store.account?.card?.king : nil),
              adorn: card?["adorn"]?.int ?? (me ? mine?.adornment ?? 0 : 0), me: me,
              guest: me ? mine == nil : !hasCard,
              known: me && mine != nil ? mine!.known : Badges.known(card?["badges"])))
        }
      }
      // signed in, but the pitch has no card of ours (a revision 2 join): the match is kept
      // for the account by the seat's proof, quietly (API.md "Claiming a match")
      let ownCard = members.first { $0["id"]?.string == you }?["card"]?.kind == .object
      if mine != nil, !ownCard, seats.contains(where: \.me) {
        Task { _ = try? await self?.claimSeat(code: code, n: n) }
      }
      let cards = await Self.work(
        engine: engine, app: GameModel.version, inputs: inputs, where: "pitch", players: seats)
      guard let self, self.momentFor == key, self.screen == .match, self.online?.link.code == code,
        self.online?.controller.head?.n == n
      else { return }
      self.show(cards, key: key)
    }
  }

  private func show(_ cards: [MomentCard], key: String) {
    let news = cards.filter(\.hasNews)
    guard !news.isEmpty else { return }
    badgeMoment = BadgeMomentState(cards: news, key: key)
  }

  /// The facts on a fresh engine of the match's own release, off the main thread (the
  /// whole match is played again). Empty when it cannot be worked out.
  nonisolated private static func work(
    engine version: String, app: String, inputs: MomentInputs, where place: String, players: [MomentSeat]
  ) async -> [MomentCard] {
    let date = Badges.today()
    return await Task.detached(priority: .userInitiated) {
      do {
        let engine = try Engine(minor: Engine.majorMinor(version), appVersion: app)
        return try Badges.moment(engine: engine, inputs: inputs, where: place, date: date, players: players)
      } catch {
        return []
      }
    }.value
  }

  /// A signed-in player's solo match, sent once with the session (`POST game`, the web's
  /// record.js `matchRecord`, its parts the api reads): the api keeps it and counts Throws
  /// and Matches for the account (backend/api/API.md "game"). A match that is not sent is
  /// not counted; nothing else waits on it.
  @discardableResult
  private static func sendSoloMatch(_ found: FinishedSoloMatch, through api: AccountAPI) async -> Bool {
    let g = JS.object([
      ("mode", .string("solo")), ("client", .string("ios")), ("engine", .string(found.engine)),
      ("start", .string(found.start)), ("actions", .array(found.actions.map(JS.raw))),
      ("hashes", .array(found.hashes.map(JS.string))),
    ])
    return (try? await api.send("game", method: "POST", body: .object([("g", g)]))) != nil
  }

  /// This seat of match `n` on the pitch kept for the signed-in account, by the proof of
  /// the member key this device holds for the pitch (never sent).
  func claimSeat(code: String, n: Int) async throws -> ClaimAnswer? {
    guard let key = KeychainPitchIdentities.shared.load(pitch: code, observing: false)?.key else { return nil }
    return try await BadgeCalls(send: account.api.sendCall).claim(pitch: code, n: n, key: key)
  }

  /// "Sign in to keep these": the sign-in sheet, then the match kept. The words to say
  /// after, or nil when nothing came of it.
  func keepMomentMatch() async -> String? {
    guard await signIn() else { return nil }
    if let online {
      guard let n = online.controller.head?.n,
        let answer = try? await claimSeat(code: online.link.code, n: n)
      else { return nil }
      await account.cards.renew()  // the next join carries the new counts
      return answer.pending ? MomentWords.keptLater : MomentWords.kept
    }
    guard let found = save.finishedMatch() else { return nil }
    // kept only once the api took it; else the card keeps its SIGN IN to try again
    guard await Self.sendSoloMatch(found, through: account.api) else { return nil }
    await account.cards.renew()
    return MomentWords.keptLater
  }

  func closeBadgeMoment() { badgeMoment = nil }
}

extension AccountAPI {
  /// The account's door as Watch and Badges take it.
  var sendCall: WatchCalls.Send {
    { [self] path, method, body in try await self.send(path, method: method, body: body) }
  }
}

/// The badge moment's card, over the winner card.
struct BadgeMomentCard: View {
  @Bindable var model: GameModel
  let moment: BadgeMomentState
  /// The winner card's go (REMATCH, PLAY AGAIN, NEXT GAME), or nil.
  let next: (label: String, run: () -> Void)?
  @State private var turned = 0.0

  var body: some View {
    let card = moment.card
    CardScreen(width: 400) {
      VStack(alignment: .leading, spacing: 10) {
        Text(MomentWords.kicker).labelStyle().foregroundStyle(Color.woodMuted)
        VStack(alignment: .leading, spacing: 8) {
          HStack(spacing: 12) {
            if let king = card.king { KingPicture(king: king, size: 56) }
            Text(card.name).cardTitle(34)
          }
          if let line = Self.lead(card) { Text(line).helperText() }
          ForEach(card.changes) { c in
            Text(Badges.changeWords(c)).font(bodyFont(17, .bold)).modifier(Chip())
              .accessibilityLabel(Badges.changeWords(c))
          }
          if !card.guest, card.adornment.to > card.adornment.from,
            let words = MomentWords.adornment[min(3, card.adornment.to)]
          {
            Text(words).font(bodyFont(17, .bold)).modifier(Chip())
          }
        }
        .opacity(card.guest ? 0.55 : 1)
        .rotation3DEffect(.degrees(turned), axis: (x: 0, y: 1, z: 0))
        if card.me && card.guest {
          Button {
            keep()
          } label: {
            Text(MomentWords.signIn).frame(maxWidth: .infinity)
          }
          .buttonStyle(WoodButton(accent: true)).disabled(moment.keeping)
        }
        if let said = moment.said { Text(said).font(bodyFont(15)).accessibilityAddTraits(.updatesFrequently) }
        if moment.cards.count > 1 {
          Text("\(moment.index + 1) of \(moment.cards.count)").helperText()
        }
      }
      .contentShape(Rectangle())
      .onTapGesture { if !moment.last { go(moment.index + 1) } }
    } buttons: {
      HStack(spacing: 12) {
        QuietButton(MomentWords.skip) { model.closeBadgeMoment() }
        if !moment.last {
          Button { go(moment.index + 1) } label: { Text(MomentWords.more).frame(maxWidth: .infinity) }
            .buttonStyle(WoodButton())
        }
        if let next {
          Button {
            model.closeBadgeMoment()
            next.run()
          } label: {
            Text(next.label).frame(maxWidth: .infinity)
          }
          .buttonStyle(WoodButton(accent: true))
        } else if moment.last {
          Button { model.closeBadgeMoment() } label: { Text(MomentWords.done).frame(maxWidth: .infinity) }
            .buttonStyle(WoodButton(accent: true))
        }
      }
      .lineLimit(1).minimumScaleFactor(0.7)
    }
    .task(id: moment.index) { await autoNext() }
  }

  static func lead(_ card: MomentCard) -> String? {
    card.guest ? (card.me ? MomentWords.wouldHave : MomentWords.theyWouldHave) : (card.me ? MomentWords.yours : nil)
  }

  private func go(_ n: Int) {
    guard n < moment.cards.count else { return model.closeBadgeMoment() }
    turned = 90
    moment.index = n
    withAnimation(.easeOut(duration: 0.35)) { turned = 0 }
  }

  /// On to the next card by itself (2.6 s, the web's), never past your own sign-in, and
  /// never under Reduce Motion's or VoiceOver's reading.
  private func autoNext() async {
    let card = moment.card
    guard !moment.last, !(card.me && card.guest), !UIAccessibility.isVoiceOverRunning else { return }
    let at = moment.index
    try? await Task.sleep(for: .milliseconds(2600))
    if !Task.isCancelled, moment.index == at, model.badgeMoment === moment { go(at + 1) }
  }

  private func keep() {
    moment.keeping = true
    Task {
      let words = await model.keepMomentMatch()
      moment.keeping = false
      if let words {
        moment.cards[moment.index].guest = false
        moment.said = words
      }
    }
  }
}

/// Settings' "N badge levels earned" (the web's src/ui/account.js `levels`), from
/// `account/badges`, while badges are on and signed in.
struct BadgeLevelsLine: View {
  let model: GameModel
  @State private var mine: MyBadges?
  var body: some View {
    Group {
      if model.badgesShown, model.account.account != nil, let mine {
        Text(MomentWords.levels(mine.levels)).helperText()
      }
    }
    .task(id: model.account.account?.id) {
      guard model.badgesShown, model.account.account != nil else { return }
      mine = try? await BadgeCalls(send: model.account.api.sendCall).mine()
    }
  }
}
