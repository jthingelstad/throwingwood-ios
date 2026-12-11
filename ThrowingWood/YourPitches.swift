import KubbPitch
import KubbRenderer
import SwiftUI

// Your pitches and a pitch's card (Throwing Wood 3.0; the web's src/ui/playing-now.js
// "Your pitches" and src/ui/pitch-card.js, docs/MULTIPLAYER.md "Your pitches"): one list
// in Playing now of the pitches a signed-in player made, plays on and follows
// (`GET account/pitches`, the latest game first; faded pitches leave it), in place of
// 2.1's "Pitches you follow". Each row: the scene's picture, the name (a button that
// opens the pitch's card), YOURS on the ones the player made, "Last game <day> · you
// played <n>", OPEN, and UNFOLLOW on a followed pitch the player did not make.

/// A pitch's card to open, by its code.
struct PitchCardCode: Identifiable, Equatable {
  let code: String
  var id: String { code }
}

struct YourPitchesSection: View {
  @Bindable var model: GameModel
  @State private var list: [PitchRecord]?
  @State private var failed = false
  @State private var card: PitchCardCode?

  var body: some View {
    if model.account.account != nil {
      VStack(alignment: .leading, spacing: 8) {
        Text(YourPitchesWords.title).labelStyle().accessibilityAddTraits(.isHeader)
        Text(YourPitchesWords.lead).helperText()
        let rows = list ?? []
        ForEach(Array(rows.enumerated()), id: \.element.code) { n, p in
          row(p, last: n == rows.count - 1)
        }
        if failed {
          Text(YourPitchesWords.offline).helperText()
        } else if list?.isEmpty == true {
          Text(YourPitchesWords.none).helperText()
        }
      }
      .accessibilityIdentifier("your-pitches")
      .task { await load() }
      .sheet(item: $card) { c in
        PitchCardSheet(model: model, code: c.code, faded: { gone in list?.removeAll { $0.code == gone } }) {
          card = nil
        }
      }
    }
  }

  /// One pitch: its picture, name, YOURS and line, then its buttons on a line of their
  /// own at the right (a phone's width does not hold all of it on one).
  private func row(_ p: PitchRecord, last: Bool) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .top, spacing: 10) {
        if let scene = p.scene, SceneWords.info[scene] != nil, let scenery = model.pitch?.scene.scenery {
          ScenePostcard(scenery: scenery, id: scene)
            .frame(width: 64, height: 37)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .padding(.top, 4)
            .accessibilityHidden(true)
        }
        VStack(alignment: .leading, spacing: 2) {
          HStack(spacing: 6) {
            Button { card = PitchCardCode(code: p.code) } label: {
              Text(p.title ?? YourPitchesWords.aPitch).font(bodyFont(17, .bold)).underline()
                .multilineTextAlignment(.leading)
                .frame(minHeight: TW.touch, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).foregroundStyle(Color.woodInk)
            .accessibilityHint(PitchCardWords.kicker)
            .accessibilityIdentifier("your-pitch-card")
            if p.mine {
              Text(YourPitchesWords.made).modifier(Chip()).fixedSize().accessibilityIdentifier("your-pitch-mine")
            }
            if p.pin {
              Image(systemName: "lock.fill").font(.system(size: 13, weight: .bold))
                .accessibilityLabel(PinWords.playingNow)
            }
          }
          Text(YourPitchesWords.line(p)).font(bodyFont(14)).foregroundStyle(Color.woodMuted)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      HStack(spacing: 10) {
        Spacer(minLength: 0)
        if p.followed && !p.mine {
          Button { unfollow(p.code) } label: { Text(YourPitchesWords.unfollow).lineLimit(1).fixedSize() }
            .buttonStyle(WoodButton())
            .accessibilityIdentifier("your-pitch-unfollow")
        }
        Button { open(p.code) } label: { Text(YourPitchesWords.open).lineLimit(1).fixedSize() }
          .buttonStyle(WoodButton())
          .accessibilityIdentifier("your-pitch-open")
      }
    }
    .accessibilityElement(children: .contain)
    .hairlineRow(last: last)
  }

  private func load() async {
    #if targetEnvironment(simulator)
      if let review = PitchCardReview.list() {
        list = review
        card = PitchCardReview.opened.map(PitchCardCode.init)
        return
      }
    #endif
    do {
      list = try await model.account.api.accountPitches()
      failed = false
    } catch {
      failed = true
    }
  }

  private func unfollow(_ code: String) {
    Task {
      do {
        try await WatchCalls(send: model.account.api.sendCall).unwatch(code)
        await load()
      } catch {
        failed = true
      }
    }
  }

  private func open(_ code: String) {
    guard let link = PitchLink(code) else { return }
    model.join(link)
  }
}

/// A pitch's card (the web's `openPitchCard`): a sheet built from `GET pitch/<code>`: the
/// scene's picture, the name, "<Scene> · <Mode>", "<n> games played here", REGULARS (up
/// to 12; none for a Quick Pitch) and OPEN. The owner alone (`mine`) sees the PIN's digits
/// and PULL UP STAKES, which asks first (KEEP IT the go button), then
/// `DELETE pitch/<code>`: the pitch fades at once and the list lets it go. A 404 is no
/// record, whatever its body.
struct PitchCardSheet: View {
  @Bindable var model: GameModel
  let code: String
  /// A card already had (a tag's answer, 3.0): shown as it is, nothing asked. Its foot is
  /// JOIN for `joinCode` (an Open pitch that has not faded), else nothing.
  var given: PitchRecord? = nil
  var joinCode: String? = nil
  /// The pitch has faded (pulled up here): the list lets it go.
  var faded: (String) -> Void = { _ in }
  let close: () -> Void

  private enum Stage: Equatable {
    case loading, none, failed
    case shown(PitchRecord, said: String?)
    case asking(PitchRecord)
  }
  @State private var stage = Stage.loading
  @State private var busy = false
  @State private var stakesSaid = ""

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        HStack {
          Text(PitchCardWords.kicker).labelStyle()
          Spacer()
          QuietButton(PitchCardWords.done, action: close).accessibilityIdentifier("pitch-card-done")
        }
        switch stage {
        case .loading:
          Text(PitchCardWords.loading).helperText()
        case .none:
          Text(PitchCardWords.none).fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("pitch-card-said")
        case .failed:
          Text(PitchCardWords.failed).accessibilityIdentifier("pitch-card-said")
          Button { Task { await load() } } label: { Text(PitchCardWords.tryAgain) }.buttonStyle(WoodButton())
        case .shown(let p, let said):
          shown(p, said: said)
        case .asking(let p):
          asking(p)
        }
      }
      .padding(.horizontal, 18).padding(.top, 24).padding(.bottom, 18)
      .frame(maxWidth: 520, alignment: .leading)
      .frame(maxWidth: .infinity)
    }
    .safeAreaInset(edge: .bottom, spacing: 0) { foot }
    .background(Color.woodPaper)
    .presentationDetents([.medium, .large])
    .presentationDragIndicator(.visible)
    .presentationCornerRadius(20)
    .accessibilityIdentifier("pitch-card")
    .task { await load() }
  }

  private func name(_ p: PitchRecord) -> String { p.title ?? YourPitchesWords.aPitch }

  private func sceneName(_ p: PitchRecord) -> String? {
    guard let s = p.scene, SceneWords.info[s] != nil else { return nil }
    return SceneID.entry(s).name
  }

  @ViewBuilder private func shown(_ p: PitchRecord, said: String?) -> some View {
    let isFaded = p.faded != nil
    HStack(spacing: 12) {
      if let scene = p.scene, SceneWords.info[scene] != nil, let scenery = model.pitch?.scene.scenery {
        ScenePostcard(scenery: scenery, id: scene)
          .frame(width: 112, height: 65)
          .clipShape(RoundedRectangle(cornerRadius: 4))
          .accessibilityHidden(true)
      }
      VStack(alignment: .leading, spacing: 3) {
        Text(name(p)).font(displayFont(28, relativeTo: .title)).foregroundStyle(Color.woodInk)
          .lineLimit(2).minimumScaleFactor(0.6)
          .accessibilityAddTraits(.isHeader)
          .accessibilityIdentifier("pitch-card-name")
        let line = PitchCardWords.line(p, sceneName: sceneName(p))
        if !line.isEmpty { Text(line).font(bodyFont(15)) }
        Text(PitchCardWords.games(p.games)).font(bodyFont(14)).foregroundStyle(Color.woodMuted)
      }
    }
    .accessibilityElement(children: .combine)
    // its tag with COPY, under a name only: with none the tag is its title (web #408)
    TagLine(tag: p.name == nil ? nil : p.tag, id: "pitch-card-tag")
    if isFaded {
      (Text(FadedWords.title).bold() + Text(" " + (said ?? FadedWords.text)))
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("pitch-card-faded")
    }
    // the owner's PIN: theirs alone to read
    if p.mine, let digits = p.pinCode {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Image(systemName: "lock.fill").font(.system(size: 15, weight: .bold)).accessibilityHidden(true)
        Text(PitchCardWords.pin).labelStyle()
        Text(digits).font(displayFont(24)).accessibilityIdentifier("pitch-card-pin")
      }
      Text(PitchCardWords.pinNote).helperText()
    }
    if p.mine { Text(PitchCardWords.yours).helperText() }
    if !p.quick {
      Rule()
      Text(PitchCardWords.regulars).labelStyle()
      if p.players.isEmpty {
        Text(PitchCardWords.regularsNone).helperText()
      } else {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(p.players.enumerated()), id: \.offset) { n, r in
            HStack(spacing: 10) {
              AvatarPicture(king: r.king, size: 32).accessibilityHidden(true)
              VStack(alignment: .leading, spacing: 0) {
                Text(r.name).font(bodyFont(16, .bold))
                // a regular's tag, where the answer carries one (a tag's page)
                TagLine(tag: r.tag, id: "tag-page-regular-tag")
              }
              Spacer(minLength: 4)
              Text(PitchCardWords.regularGames(r.games)).font(bodyFont(14)).foregroundStyle(Color.woodMuted)
            }
            .accessibilityElement(children: .combine)
            .hairlineRow(last: n == p.players.count - 1)
          }
        }
        .accessibilityIdentifier("pitch-card-regulars")
      }
    }
  }

  /// OPEN, and the owner's PULL UP STAKES: kept at the sheet's foot, in reach at half
  /// height however many regulars there are. A faded pitch has neither.
  @ViewBuilder private var foot: some View {
    if given != nil {
      if let joinCode {
        HStack(spacing: 12) {
          Spacer(minLength: 0)
          Button { open(joinCode) } label: { Text(TagWords.join).frame(minWidth: 120) }
            .buttonStyle(WoodButton(accent: true))
            .accessibilityIdentifier("tag-page-join")
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
        .background(alignment: .top) {
          Color.woodPaper.ignoresSafeArea(edges: .bottom).overlay(alignment: .top) { Rule() }
        }
      }
    } else if case .shown(let p, _) = stage, p.faded == nil {
      HStack(spacing: 12) {
        if p.mine {
          QuietButton(PitchCardWords.stakes) {
            stakesSaid = ""
            stage = .asking(p)
          }
          .accessibilityIdentifier("pitch-card-stakes")
        }
        Spacer(minLength: 0)
        Button { open(p.code) } label: { Text(PitchCardWords.open).frame(minWidth: 120) }
          .buttonStyle(WoodButton(accent: true))
          .accessibilityIdentifier("pitch-card-open")
      }
      .padding(.horizontal, 18).padding(.vertical, 10)
      .frame(maxWidth: 520)
      .frame(maxWidth: .infinity)
      .background(alignment: .top) {
        Color.woodPaper.ignoresSafeArea(edges: .bottom).overlay(alignment: .top) { Rule() }
      }
    }
  }

  // PULL UP STAKES asks first: KEEP IT is the go button, PULL UP STAKES quiet
  @ViewBuilder private func asking(_ p: PitchRecord) -> some View {
    Text(PitchCardWords.stakesTitle(name(p))).cardTitle()
      .accessibilityIdentifier("stakes-title")
    Text(PitchCardWords.stakesLead).fixedSize(horizontal: false, vertical: true)
    if !stakesSaid.isEmpty { Text(stakesSaid).helperText().accessibilityIdentifier("stakes-said") }
    HStack(spacing: 12) {
      QuietButton(PitchCardWords.stakes) { pullUp(p) }
        .disabled(busy)
        .accessibilityIdentifier("stakes-yes")
      Spacer(minLength: 0)
      // not while the DELETE is out: it could not keep the pitch any more
      Button { stage = .shown(p, said: nil) } label: { Text(PitchCardWords.keep).frame(minWidth: 120) }
        .buttonStyle(WoodButton(accent: true))
        .disabled(busy)
        .accessibilityIdentifier("stakes-no")
    }
    .padding(.top, 6)
  }

  private func load() async {
    if let given {
      stage = .shown(given, said: nil)
      return
    }
    stage = .loading
    #if targetEnvironment(simulator)
      if let review = PitchCardReview.record(code) {
        stage = PitchCardReview.mode == "stakes" ? .asking(review) : .shown(review, said: nil)
        return
      }
    #endif
    do {
      if let p = try await model.account.api.pitchRecord(code: code) {
        stage = .shown(p, said: nil)
      } else {
        stage = .none
      }
    } catch {
      stage = .failed
    }
  }

  private func pullUp(_ p: PitchRecord) {
    busy = true
    stakesSaid = ""
    Task {
      defer { busy = false }
      do {
        try await model.account.api.pullUpStakes(code: p.code)
        faded(p.code)
        stage = .shown(p.fadedNow(), said: PitchCardWords.stakesDone(name(p)))
      } catch {
        stakesSaid =
          (error as? PitchError)?.code == "not-owner" ? PitchCardWords.stakesNotOwner : PitchCardWords.stakesFailed
      }
    }
  }

  private func open(_ code: String) {
    guard let link = PitchLink(code) else { return }
    close()
    model.join(link)
  }
}

#if targetEnvironment(simulator)
  /// PITCH_CARD_REVIEW (simulator only, with REVIEW_ACCOUNT and SOCIAL=accounts,pitches):
  /// Your pitches and the card with invented pitches, no api asked. `list`: the list
  /// alone; `mine`: the owner's card with its PIN; `theirs`: someone else's; `stakes`: the
  /// owner's, asked to pull up.
  enum PitchCardReview {
    static var mode: String? { ProcessInfo.processInfo.environment["PITCH_CARD_REVIEW"] }
    static let day = 86_400_000
    static var now: Int { Int(Date().timeIntervalSince1970 * 1000) }
    static func list() -> [PitchRecord]? {
      guard mode != nil else { return nil }
      return [
        fake("k7mpq2rstwxz", "Kelp Cove", "beach", .nearby, mine: true, pin: "4071", last: now - 3_600_000, plays: 9),
        fake("b4cdf6ghjk2m", "Frosty Lantern", "snow", .open, last: now - day, plays: 4, followed: true),
        fake("x9rtv3wqpm7n", "Salty Moss", "day", .invite, last: now - 9 * day, plays: 1, followed: true),
      ]
    }
    static func record(_ code: String) -> PitchRecord? {
      list()?.first { $0.code == code }
    }
    /// The card the review opens at once: the owner's, or someone else's for `theirs`.
    static var opened: String? {
      guard let mode, mode != "list", let list = list() else { return nil }
      return list[mode == "theirs" ? 1 : 0].code
    }
    static func fake(
      _ code: String, _ name: String, _ scene: String, _ mode: PitchVisibility, mine: Bool = false, pin: String? = nil,
      last: Int, plays: Int, followed: Bool = false
    ) -> PitchRecord {
      PitchRecord.read(
        try? JSONNode.parse(
          ASCIIJSON.encode(JS.object([
            ("code", .string(code)), ("name", .string(name)), ("scene", .string(scene)), ("mode", .string(mode.rawValue)),
            ("mine", .bool(mine)), ("pin", .bool(pin != nil)), ("pinCode", pin.map(JS.string) ?? .null),
            ("last", .int(last)), ("games", .int(plays * 3)), ("plays", .int(plays)),
            ("played", .bool(true)), ("followed", .bool(followed)), ("regulars", .int(3)),
            // an invented tag, from the pitch's code
            ("tag", .string("#P" + code.uppercased().filter { Tags.alphabet.contains($0) }.prefix(7))),
            (
              "players",
              .array([
                .object([("name", .string("Jolly Pine")), ("king", .string("snow-king")), ("games", .int(14))]),
                .object([("name", .string("Brave Birch")), ("king", .string("day-king")), ("games", .int(9))]),
                .object([("name", .string("Mighty Maple")), ("king", .string("mars-king")), ("games", .int(2))]),
              ])
            ),
          ]))))!
    }
  }
#endif

/// PITCHES YOU PLAY ON MOST (3.0; the web's account.js `topPlayed`): on your own profile,
/// your top three pitches by your games there (`plays` on account/pitches), while pitches
/// are on. None played on: no row. `AccountRows` loads `top` (`PlayedMostRow.load`).
struct PlayedMostRow: View {
  let top: [PitchRecord]
  var body: some View {
    if !top.isEmpty {
      VStack(alignment: .leading, spacing: 0) {
        Text(YourPitchesWords.mostYours).labelStyle().padding(.bottom, 4)
        ForEach(Array(top.enumerated()), id: \.element.code) { n, p in
          HStack {
            Text(p.title ?? YourPitchesWords.aPitch).font(bodyFont(16, .bold))
            Spacer(minLength: 4)
            Text(YourPitchesWords.games(p.plays)).font(bodyFont(14)).foregroundStyle(Color.woodMuted)
          }
          .accessibilityElement(children: .combine)
          .hairlineRow(last: n == top.count - 1)
        }
      }
      .accessibilityIdentifier("account-pitches")
    }
  }

  /// What the load depends on: the account, and whether pitches are on.
  struct Load: Equatable {
    let account: String?
    let on: Bool
    @MainActor init(_ model: GameModel) {
      account = model.account.account?.id
      on = model.socialOn(.pitches)
    }
  }

  /// Your top three pitches; none while pitches are off or signed out, and none on a
  /// failure (the row is only ever extra).
  @MainActor static func load(_ model: GameModel) async -> [PitchRecord] {
    guard model.socialOn(.pitches), model.account.account != nil else { return [] }
    #if targetEnvironment(simulator)
      if let review = PitchCardReview.list() { return YourPitchesWords.topPlayed(review) }
    #endif
    return YourPitchesWords.topPlayed((try? await model.account.api.accountPitches()) ?? [])
  }
}
