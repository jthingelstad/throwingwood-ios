import KubbPitch
import KubbRenderer
import SwiftUI

// The pitch lobby's sheets (Throwing Wood 3.0 polish, the LobbySheets board; the web's
// src/ui/lobby-sheets.js): a person's (facts, three top badges, VIEW PROFILE, MUTE
// HOLLERS, and for the host a wood band with MOVE TO TEAM and REMOVE FROM PITCH), a bot's
// (its level bar and REMOVE BOT for the host, how that level plays for everyone), who is
// watching, and This game's options. Short sheets from the foot over the lobby; a kicker
// and one quiet word at the top right that closes it.

/// The frame every lobby sheet shares: the kicker and CLOSE (or DONE), what it holds,
/// the host's band across its foot. As tall as what it holds (measured).
struct LobbySheetFrame<Content: View, Band: View>: View {
  let kicker: String
  var closeWord = LobbyWords.close
  let id: String
  let close: () -> Void
  @ViewBuilder let content: () -> Content
  @ViewBuilder let band: () -> Band
  @State private var height: CGFloat = 260

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        VStack(alignment: .leading, spacing: 14) {
          HStack(alignment: .firstTextBaseline) {
            Text(kicker).font(bodyFont(15, .semibold, relativeTo: .subheadline)).foregroundStyle(Color.woodInk)
              .lineLimit(1)
            Spacer(minLength: 8)
            QuietButton(closeWord, action: close).accessibilityIdentifier("\(id)-close")
          }
          content()
        }
        .padding(.horizontal, TW.cardPadding).padding(.top, 14).padding(.bottom, 16)
        band()
      }
      .frame(maxWidth: 520, alignment: .leading)
      .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
    }
    .scrollBounceBehavior(.basedOnSize)
    .background(Color.woodPaper)
    .presentationDetents([.height(min(height + 8, 640)), .large])
    .presentationDragIndicator(.visible)
    .presentationCornerRadius(20)
    .presentationBackground(Color.woodPaper)
    .accessibilityIdentifier(id)
  }
}

extension LobbySheetFrame where Band == EmptyView {
  init(
    kicker: String, closeWord: String = LobbyWords.close, id: String, close: @escaping () -> Void,
    @ViewBuilder content: @escaping () -> Content
  ) {
    self.init(kicker: kicker, closeWord: closeWord, id: id, close: close, content: content) { EmptyView() }
  }
}

/// The host's wood band at a sheet's foot: "You are the host", then its quiet acts.
struct HostBand<Acts: View>: View {
  @ViewBuilder let acts: () -> Acts
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(LobbyWords.hostBand).font(bodyFont(15, .semibold, relativeTo: .subheadline)).foregroundStyle(Color.woodInk)
      acts()
    }
    .padding(.horizontal, TW.cardPadding).padding(.vertical, 14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color.woodGold.opacity(0.3))
    .overlay(alignment: .top) { Rectangle().fill(Color.woodInk).frame(height: TW.line) }
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("player-sheet-band")
  }
}

/// A person's sheet in the lobby: another player, a guest, or (with pitches off) just a
/// name. The host's band moves them to the other team or takes them off this pitch.
struct LobbyPersonSheet: View {
  let model: GameModel
  let who: PlayerWho
  /// A name alone (the pitches part off): no "· guest", no line.
  var plain = false
  var mute: MuteHollers? = nil
  /// The host's: the side to move to (nil for a watcher) and the removal (asked first).
  var move: (side: String, go: () -> Void)? = nil
  var remove: (() -> Void)? = nil
  let close: () -> Void
  @State private var muted: Bool?
  @State private var full = false

  var body: some View {
    if full, case .player(_, _, let card, _) = who {
      PlayerPage(model: model, tag: card.tag, given: card, opensPitches: false, close: close)
        .background(Color.woodPaper)
        .presentationDetents([.large])
        .presentationBackground(Color.woodPaper)
    } else {
      LobbySheetFrame(kicker: LobbyWords.player, id: "player-sheet", close: close) {
        head
        if case .player(_, _, let card, _) = who { badges(card) }
        if case .player = who {
          Button { full = true } label: { Text(PlayerWords.view).frame(maxWidth: .infinity) }
            .buttonStyle(WoodButton())
            .accessibilityIdentifier("player-view")
        }
        if let mute {
          let on = muted ?? mute.on
          VStack(alignment: .leading, spacing: 4) {
            QuietButton(on ? PlayerWords.unmute : PlayerWords.mute) {
              mute.set(!on)
              muted = !on
            }
            .accessibilityAddTraits(on ? .isSelected : [])
            .accessibilityIdentifier("player-mute")
            if on {
              Text(PlayerWords.muted).font(bodyFont(14)).foregroundStyle(Color.woodMuted)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("player-muted")
            }
          }
        }
      } band: {
        if move != nil || remove != nil {
          HostBand {
            if let move {
              QuietButton(LobbyWords.move(move.side)) {
                close()
                move.go()
              }
              .accessibilityIdentifier("player-move")
            }
            if let remove {
              QuietButton(LobbyWords.remove) {
                close()
                remove()
              }
              .accessibilityIdentifier("member-kick")
            }
          }
        }
      }
    }
  }

  private var name: String {
    switch who {
    case .player(_, let n, _, _), .guest(_, let n, _): n
    case .bot(_, let level, _): LobbyWords.botName(level)
    }
  }

  private var head: some View {
    HStack(alignment: .center, spacing: 14) {
      switch who {
      case .player(_, _, let card, _):
        FacePicture(face: .card(king: card.king.isEmpty ? "day-king" : card.king), size: 64)
      default:
        FacePicture(face: .guest, size: 64)
      }
      VStack(alignment: .leading, spacing: 3) {
        (Text(name).font(displayFont(28, relativeTo: .title)).foregroundStyle(Color.woodInk)
          + Text(guestMark).font(bodyFont(16)).foregroundStyle(Color.woodMuted))
          .lineLimit(2).minimumScaleFactor(0.7)
          .accessibilityAddTraits(.isHeader)
          .accessibilityIdentifier("player-sheet-name")
        switch who {
        case .player(_, _, let card, _):
          let line = PlayerWords.cardLine(avatar: Art.avatarName(card.king), card: card)
          if !line.isEmpty {
            Text(line).font(bodyFont(15)).foregroundStyle(Color.woodInk)
              .fixedSize(horizontal: false, vertical: true)
              .accessibilityIdentifier("player-line")
          }
          TagLine(tag: card.tag, id: "player-tag", chip: true)
        case .guest where !plain:
          Text(LobbyWords.noProfile).font(bodyFont(15)).foregroundStyle(Color.woodMuted)
        default:
          EmptyView()
        }
      }
      Spacer(minLength: 0)
    }
  }
  private var guestMark: String {
    if case .guest = who, !plain { return " · \(LobbyWords.guest)" }
    return ""
  }

  /// Their three top badges (the web's `topBadges(…, 3)`): the coin, its name, its level.
  @ViewBuilder private func badges(_ card: MemberCard) -> some View {
    let top = BadgeDefs.current.map { PlayerWords.top(BadgeBoard(list: $0, known: card.badges ?? [:]), 3) } ?? []
    if !top.isEmpty {
      VStack(alignment: .leading, spacing: 8) {
        Text(LobbyWords.topBadges).font(bodyFont(15, .semibold, relativeTo: .subheadline)).foregroundStyle(Color.woodInk)
        HStack(alignment: .top, spacing: 12) {
          ForEach(top) { b in
            VStack(spacing: 2) {
              BadgeCoin(badge: b.id, level: b.level, size: 56, steps: b.steps)
              Text(b.name).font(bodyFont(14, .semibold)).foregroundStyle(Color.woodInk)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
              Text(BadgeWords.level(b)).font(bodyFont(14)).foregroundStyle(Color.woodMuted)
            }
            .frame(width: 88)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(BadgeWords.title(b.name, BadgeWords.level(b)))
          }
        }
        .accessibilityIdentifier("player-top")
      }
    }
  }
}

/// A bot's sheet: its face and name, the host's level bar, how that level plays, and the
/// host's REMOVE BOT. A bot's name follows its level ("Club Bot").
struct LobbyBotSheet: View {
  let seat: LobbySeat
  let host: Bool
  let setLevel: (String) -> Void
  let remove: () -> Void
  let close: () -> Void
  @State private var level: String?

  var body: some View {
    let shown = level ?? seat.level
    LobbySheetFrame(kicker: LobbyWords.bot, id: "player-sheet", close: close) {
      HStack(spacing: 14) {
        FacePicture(face: .bot(level: shown), size: 64)
        Text(SeatWords.saysBot(seat.name) ? LobbyWords.botName(shown) : seat.name)
          .font(displayFont(28, relativeTo: .title)).foregroundStyle(Color.woodInk)
          .accessibilityAddTraits(.isHeader)
          .accessibilityIdentifier("player-sheet-name")
        Spacer(minLength: 0)
      }
      if host, seat.shownLevel != "kid" {
        VStack(alignment: .leading, spacing: 6) {
          Text(LobbyWords.level).labelStyle().foregroundStyle(Color.woodInk)
          Segmented(
            label: LobbyWords.level, choices: LobbyWords.botLevels.map { ($0.0, $0.1) },
            value: Binding(get: { shown }, set: { v in
              level = v
              setLevel(v)
            }),
            full: true)
        }
        .accessibilityIdentifier("bot-level")
      }
      Text(LobbyWords.botPlays[seat.shownLevel == "kid" ? "beginner" : shown]?.line ?? "")
        .font(bodyFont(16)).foregroundStyle(Color.woodInk)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("bot-line")
      if host {
        QuietButton(LobbyWords.removeBot) {
          close()
          remove()
        }
        .accessibilityIdentifier("seat-remove")
      }
    }
  }
}

/// Who is watching: a row a watcher, each opening their sheet. No removal here: only the
/// host's REMOVE FROM PITCH in a person's sheet takes a watcher off.
struct WatchersSheet: View {
  let kicker: String
  let rows: [(id: String, name: String, guest: Bool, face: PitchFace)]
  let open: (String) -> Void
  let close: () -> Void
  var body: some View {
    LobbySheetFrame(kicker: kicker, closeWord: LobbyWords.done, id: "watchers-sheet", close: close) {
      Text(LobbyWords.watchingTitle(rows.count)).cardTitle(30)
      VStack(spacing: 0) {
        ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
          if i > 0 { Rule() }
          Button { open(r.id) } label: {
            HStack(spacing: 12) {
              FacePicture(face: r.face, size: 40)
              (Text(r.name).font(bodyFont(17, .semibold)).foregroundStyle(Color.woodInk)
                + Text(r.guest ? " · \(LobbyWords.guest)" : "").font(bodyFont(16)).foregroundStyle(Color.woodMuted))
                .lineLimit(2)
              Spacer(minLength: 4)
              Image(systemName: "chevron.right").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.woodInk)
                .accessibilityHidden(true)
            }
            .frame(minHeight: 60)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("watcher-row")
        }
      }
    }
  }
}

/// This game's options: the host's bars with their notes, or everyone else's words with
/// who sets them. In a sheet on a phone (OPTIONS), open beside the teams on a wide window.
struct LobbyOptions: View {
  let model: GameModel, online: OnlinePitch
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      ForEach(rows) { option in
        if option.id == "computer" {
          if let form = online.computerRow {
            ComputerRow(model: model, online: online, option: option, form: form)
              .accessibilityIdentifier("lobby-opt-computer")
          }
        } else {
          row(option)
        }
      }
      if !online.isHost, let host = online.members.first(where: \.host)?.name {
        Text(LobbyWords.setBy(host)).font(bodyFont(15)).foregroundStyle(Color.woodMuted)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("lobby-options-who")
      }
    }
  }

  /// The engine's rows but the scene (the owner's CHANGE SCENE), the set and Games, in the
  /// lobby's order. A house pitch's bots
  /// stay at its level: no empty-side row there.
  private var rows: [MatchOption] {
    online.optionRows
      .filter { !["scene", "set", "games"].contains($0.id) }
      .filter { $0.id != "computer" || online.houseLevel == nil }
      .sorted { (LobbyWords.order.firstIndex(of: $0.id) ?? 99) < (LobbyWords.order.firstIndex(of: $1.id) ?? 99) }
  }

  @ViewBuilder private func row(_ option: MatchOption) -> some View {
    let label = LobbyWords.rows[option.id] ?? option.label
    let value = online.options[option.id] ?? ""
    let words = option.choices.map { ($0[0], LobbyWords.values[option.id]?[$0[0]] ?? $0[1]) }
    if online.isHost {
      VStack(alignment: .leading, spacing: 6) {
        Text(label).labelStyle().foregroundStyle(Color.woodInk)
        if words.count <= 4 {
          Segmented(
            label: label, choices: words,
            value: Binding(get: { value }, set: { v in model.runOnline { try await online.option(option.id, v) } }),
            full: true)
        } else {
          ChoiceList(
            label: label, choices: words,
            value: Binding(get: { value }, set: { v in model.runOnline { try await online.option(option.id, v) } }))
        }
        if let note = LobbyWords.notes[option.id]?[value] {
          Text(note).font(bodyFont(14, relativeTo: .footnote)).foregroundStyle(Color.woodMuted)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("lobby-opt-\(option.id)")
    } else {
      HStack {
        Text(label).font(bodyFont(16)).foregroundStyle(Color.woodInk)
        Spacer(minLength: 8)
        Text(words.first { $0.0 == value }?.1 ?? value).font(bodyFont(16, .bold)).foregroundStyle(Color.woodInk)
      }
      .frame(minHeight: 32)
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier("lobby-opt-\(option.id)")
    }
  }
}
