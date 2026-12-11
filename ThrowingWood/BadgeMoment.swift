import KubbEngine
import KubbPitch
import KubbRenderer
import Observation
import SwiftUI

// The badge moment (Throwing Wood 2.1; the plan's "The badge moment at the end of a
// match", Jamie, 2026-12-08), the web's src/ui/badge-moment.js and src/game/badge-flow.js:
// at a match's end, before the winner card (2.1.2, the MatchEnd board: the web's
// `momentThenWinner`), each player's card turns over in turn, yours first, and the badges
// this match made new flip in on it, "Triple, Club". Bots sit out. It waits for a tap:
// NEXT (the one go button) goes to the next card and then the winner card, SKIP straight
// to it; nothing moves on by itself. The winner card shows at once when the match made
// nothing new or the facts failed, and after 8 s when they are slow (a moment ready later
// is not shown). Another guest's card shows what the match would have given them, faded;
// your own guest card is plain, with "Sign in to keep these" across it, which opens the
// sign-in sheet and keeps the match (a pitch's by claiming its seat, a solo match by
// sending it with the session).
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

  /// The alerts ask (the MatchEnd board's third panel): after a signed-in player's first
  /// online match that is not on a house pitch, once a device, in place of the winner
  /// card's buttons when they leave it (NEXT GAME, LOBBY or HOME). iOS's own question comes
  /// only after FOLLOW, never at launch. The web has none until web push.
  var alertsAskDue: Bool {
    guard let online, account.account != nil, !online.observing, !online.kidPitch, online.houseLevel == nil,
      pitch?.need?.kind == "over"
    else { return false }
    return !UserDefaults.standard.bool(forKey: Self.alertsAskedKey)
  }

  static let alertsAskedKey = "pitch.alertsAsked"

  /// The ask was shown: never again on this device, whatever the answer.
  func alertsAsked() { UserDefaults.standard.set(true, forKey: Self.alertsAskedKey) }

  /// FOLLOW: follows the pitch (as the lobby's FOLLOW does), then asks iOS for alerts.
  /// Nil once followed; a refusal's words (`WatchWords.refusal`) when the follow failed,
  /// and then iOS is not asked.
  func followAfterMatch() async -> String? {
    guard let code = online?.link.code else { return WatchWords.offline }
    do {
      try await WatchCalls(send: account.api.sendCall).watch(code)
    } catch {
      return WatchWords.refusal((error as? PitchError)?.code ?? "closed")
    }
    await PushAlerts.shared.ask()
    return nil
  }

  /// How long the winner card waits for slow facts (the web's MOMENT_WAIT_MS).
  static let momentWait = Duration.seconds(8)

  /// The match is over (the winner is known): the badge moment first, then the winner card
  /// (the MatchEnd board, the web's `momentThenWinner`). The winner card is held while the
  /// moment is worked out, once a match, and shows when it closes, at once when nothing is
  /// new or anything failed, and after 8 s when the facts are slow. A signed-in player's
  /// solo match is sent with the session first (`POST game`), so it earns Throws and Matches.
  func matchEnded() {
    countMatchFinished()
    if let w = pitch?.need?.winner?.winner { endOnlineGame(winner: w) }
    guard let key = startBadgeMoment() else { return }
    winnerHold = key
    Task { @MainActor [weak self] in
      try? await Task.sleep(for: Self.momentWait)
      self?.releaseWinner(key)
    }
  }

  /// The match moved on under the moment (a new match, the lobby): it goes quietly, with
  /// no winner card after.
  func dropMoment() {
    badgeMoment = nil
    winnerHold = nil
  }

  /// The winner card of match `key`, unless its moment is on the screen.
  private func releaseWinner(_ key: String) {
    guard winnerHold == key, badgeMoment?.key != key else { return }
    winnerHold = nil
  }

  /// Starts working the moment out; its key, or nil when there is none to wait for.
  private func startBadgeMoment() -> String? {
    guard badgesShown, sealed == nil, pitch?.need?.kid != true, pitch?.need?.kind == "over" else { return nil }
    if let online {
      return startPitchMoment(online)
    } else {
      return startSoloMoment()
    }
  }

  private func startSoloMoment() -> String? {
    guard let found = save.finishedMatch(), found.complete, Badges.engineHas(found.engine),
      let key = found.finalHash, momentFor != key
    else { return nil }
    momentFor = key
    let inputs = MomentInputs(
      start: found.start, log: zip(found.actions, found.hashes).map { ($0, Optional($1)) })
    let store = account
    // the name the match was played under: the profile's for a signed-in player
    let deviceName = playedName
    let names = pitch?.names
    Task { @MainActor [weak self] in
      // every way out shows the winner card, unless the moment is up
      defer { self?.releaseWinner(key) }
      let signedIn = store.account != nil
      // guest or not from the account state, never from a badges call that failed
      let who = await BadgeCalls(send: store.api.sendCall).momentSelf(signedIn: signedIn)
      // the match with the session, before the moment: the api counts it for the account,
      // even when the badges call failed and no moment shows (Codex on #250)
      if signedIn, who?.guest != true {
        await Self.sendSoloMatch(found, through: store.api)
        await store.cards.renew()  // the next join carries the new counts
      }
      guard let who else { return }
      let shown = names.map { $0.valid(.player, deviceName).ok } == true ? deviceName : (found.name ?? deviceName)
      let seat = MomentSeat(
        name: shown, king: store.account?.card?.king, me: true,
        guest: who.guest, known: who.mine?.known ?? [:])
      let cards = await Self.work(
        engine: found.engine, app: GameModel.version, inputs: inputs, where: "device", players: [seat])
      // still this match's winner card: not a rematch started meanwhile
      guard let self, self.momentFor == key, self.screen == .match, self.online == nil,
        self.pitch?.need?.kind == "over", self.save.finishedMatch()?.finalHash == key
      else { return }
      self.show(cards, key: key)
    }
    return key
  }

  private func startPitchMoment(_ online: OnlinePitch) -> String? {
    let controller = online.controller
    guard !online.observing, !online.kidPitch, let n = controller.head?.n,
      Badges.engineHas(controller.engine.engineVersion)
    else { return nil }
    let key = "\(online.link.code)#\(n)"
    guard momentFor != key else { return nil }
    momentFor = key
    let code = online.link.code
    let engine = controller.engine.engineVersion
    let store = account
    Task { @MainActor [weak self] in
      defer { self?.releaseWinner(key) }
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
      guard let who = await BadgeCalls(send: store.api.sendCall).momentSelf(signedIn: store.account != nil) else {
        return
      }
      let mine = who.mine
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
              me: me,
              guest: me ? who.guest : !hasCard,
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
    return key
  }

  /// The moment, while the winner card still waits for it (a moment ready after the wait
  /// is not shown, so it never comes over the winner card).
  private func show(_ cards: [MomentCard], key: String) {
    let news = cards.filter(\.hasNews)
    guard !news.isEmpty, winnerHold == key else { return }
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

  /// NEXT past the last card, or SKIP: the winner card.
  func closeBadgeMoment() {
    badgeMoment = nil
    winnerHold = nil
  }
}

extension AccountAPI {
  /// The account's door as Watch and Badges take it.
  var sendCall: WatchCalls.Send {
    { [self] path, method, body in try await self.send(path, method: method, body: body) }
  }
}

/// The badge moment's card, before the winner card (the web's `openBadgeMoment`, the
/// MatchEnd board): NEW LEVEL, who (avatar and name), the lead badge's coin, "Double ·
/// Club", the line under it and the way to the next level, the rest of the changes with
/// their icons, ALSO CLOSER on your own card, then ALL BADGES, SKIP and NEXT, the one go
/// button (on the last card it goes to the winner card).
struct BadgeMomentCard: View {
  @Bindable var model: GameModel
  let moment: BadgeMomentState
  @State private var turned = 0.0
  @State private var board: BadgesOpen?

  struct BadgesOpen: Identifiable {
    let board: BadgeBoard
    let start: String?
    var id: String { start ?? "" }
  }

  var body: some View {
    let card = moment.card
    // the moment is the engine's own (docs/ONLINE.md "Badges from the server"; Codex on
    // #239): its changes and the way to the next level from one list
    let list = BadgeDefs.engine
    let after = list.map { BadgeBoard(list: $0, known: card.after) }
    let top = BadgeBoard.topChange(card.changes)
    let lead = top.flatMap { after?.badge($0.id) }
    let rest = card.changes.filter { $0 != top || lead == nil }
    let mine = card.me && !card.guest
    CardScreen(width: 400) {
      VStack(spacing: 12) {
        Text(MomentWords.kicker(card)).labelStyle().foregroundStyle(Color.woodMuted)
          .frame(maxWidth: .infinity, alignment: .leading)
          .accessibilityIdentifier("badge-kicker")
        VStack(spacing: 12) {
          HStack(spacing: 8) {
            AvatarPicture(king: card.king ?? "day", size: 32)
            Text(card.name).font(bodyFont(16, .bold)).lineLimit(1).minimumScaleFactor(0.7)
          }
          .accessibilityElement(children: .combine)
          if card.guest {
            Text(card.me ? MomentWords.wouldHave : MomentWords.theyWouldHave).helperText()
              .multilineTextAlignment(.center)
          }
          if let top, let lead { leadView(card, top: top, lead: lead) }
          if !rest.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
              ForEach(rest) { c in
                HStack(spacing: 10) {
                  BadgeIcon(badge: c.id, level: c.to, size: 52)
                  Text(Badges.changeWords(c)).font(bodyFont(16, .bold))
                  Spacer(minLength: 0)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Badges.changeWords(c))
              }
            }
          }
          if card.me, let after {
            let closer = after.alsoCloser(card.changes)
            if !closer.isEmpty {
              VStack(alignment: .leading, spacing: 8) {
                Text(MomentWords.closer).labelStyle().foregroundStyle(Color.woodInk)
                ForEach(closer, id: \.badge.id) { x in
                  VStack(alignment: .leading, spacing: 4) {
                    HStack {
                      Text(x.badge.name).font(bodyFont(15, .bold))
                      Spacer(minLength: 8)
                      Text(x.way.toNext ?? "").font(bodyFont(14)).foregroundStyle(Color.woodMuted)
                    }
                    BadgeBar(pct: x.way.pct)
                  }
                  .accessibilityElement(children: .combine)
                }
              }
              .padding(.top, 6)
              .frame(maxWidth: .infinity, alignment: .leading)
              .accessibilityIdentifier("badge-closer")
            }
          }
        }
        .opacity(card.guest && !card.me ? 0.55 : 1)
        .rotation3DEffect(.degrees(turned), axis: (x: 0, y: 1, z: 0))
        if card.me && card.guest {
          Button {
            keep()
          } label: {
            Text(MomentWords.signIn).frame(maxWidth: .infinity)
          }
          .buttonStyle(WoodButton()).disabled(moment.keeping)
          .accessibilityIdentifier("badge-signin")
        }
        if let said = moment.said {
          Text(said).font(bodyFont(15)).accessibilityAddTraits(.updatesFrequently)
        }
        if moment.cards.count > 1 {
          Text("\(moment.index + 1) of \(moment.cards.count)").helperText()
        }
      }
      .frame(maxWidth: .infinity)
      .contentShape(Rectangle())
      .onTapGesture { if !moment.last { go(moment.index + 1) } }
    } buttons: {
      HStack(spacing: 12) {
        if mine, let after {
          QuietButton(MomentWords.all) {
            // every badge, the served list's, with this match counted
            let all = BadgeDefs.current.map { BadgeBoard(list: $0, known: card.after) } ?? after
            board = BadgesOpen(board: all, start: top?.id)
          }
            .accessibilityIdentifier("badge-all")
        }
        QuietButton(MomentWords.skip) { model.closeBadgeMoment() }
          .accessibilityIdentifier("badge-skip")
        // NEXT: the next card, then the winner card; it waits for the tap
        Button { go(moment.index + 1) } label: { Text(MomentWords.next).frame(maxWidth: .infinity) }
          .buttonStyle(WoodButton(accent: true))
          .accessibilityIdentifier("badge-next")
      }
      .lineLimit(1).minimumScaleFactor(0.7)
    }
    .fullScreenCover(item: $board) { o in BadgesSheet(board: o.board, start: o.start) { board = nil } }
    .onAppear {
      // the review pictures' Badges sheet, and one badge (simulator only)
      #if targetEnvironment(simulator)
        let review = ProcessInfo.processInfo.environment["BADGES_REVIEW"]
        if let review, let mine = BadgesReview.mine(), let list = BadgeDefs.current {
          let full = BadgeBoard(list: list, known: mine.known, earned: mine.earned)
          let start = review == "detail" ? "double" : review == "served-detail" ? "tester" : nil
          board = BadgesOpen(board: full, start: start)
        }
      #endif
    }
  }

  /// The lead: its coin at 120, "Double · Club", the line, and the way to the next level.
  private func leadView(_ card: MomentCard, top: BadgeChange, lead: BoardBadge) -> some View {
    let way = BadgeBoard.progress(lead)
    let level = (Badges.levels.firstIndex(of: top.to) ?? 0) + 1
    return VStack(spacing: 10) {
      BadgeCoin(badge: lead.id, level: level, size: 120)
      Text(BadgeWords.title(lead.name, top.to)).font(displayFont(30, relativeTo: .title))
        .foregroundStyle(Color.woodInk).multilineTextAlignment(.center)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("badge-title")
      Text(MomentWords.said(card, lead: lead)).font(bodyFont(15)).multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
      if let toNext = way.toNext {
        VStack(alignment: .leading, spacing: 4) {
          BadgeBar(pct: way.pct)
          Text(toNext).font(bodyFont(14)).foregroundStyle(Color.woodMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
      }
    }
  }

  private func go(_ n: Int) {
    guard n < moment.cards.count else { return model.closeBadgeMoment() }
    turned = 90
    moment.index = n
    withAnimation(.easeOut(duration: 0.35)) { turned = 0 }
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
