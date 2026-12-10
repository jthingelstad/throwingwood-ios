import KubbEngine
import KubbPitch
import KubbRenderer
import SwiftUI

// The Badges board (Throwing Wood 2.1.2; the design's Badges board), the web's
// src/ui/badges-board.js: every badge with its coin, its pips and the way to its next
// level. The profile's BADGES row shows the four newest coins and opens the Badges sheet;
// a coin opens that badge. The rules and counts are the engine's (`badges.list`) and the
// api's (`account/badges`); `BadgeBoard` (KubbPitch) arranges them.

/// Every badge as the newest engine lists it, read once.
@MainActor enum BadgeDefs {
  private static var read: BadgeList??
  static var current: BadgeList? {
    if let read { return read }
    let list = (try? Engine(appVersion: GameModel.version)).flatMap { BadgeList.of($0) }
    read = .some(list)
    return list
  }
}

/// A badge's coin at its level (the web's `coin`): its picture at the level reached, or
/// the Beginner's picture in grey inside a dashed ring while not yet.
struct BadgeCoin: View {
  let badge: String
  /// 0 not yet, 1 Beginner, 2 Club, 3 Pro.
  let level: Int
  let size: CGFloat
  var body: some View {
    let at = Badges.levels[max(0, level - 1)]
    ZStack {
      if level > 0 {
        BadgeIcon(badge: badge, level: at, size: size)
      } else {
        BadgeIcon(badge: badge, level: at, size: size).grayscale(1).opacity(0.6)
        Circle().strokeBorder(Color.woodInk, style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
          .frame(width: size + 8, height: size + 8)
      }
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}

/// Three marks, one inked per level (the web's `pips`).
struct BadgePips: View {
  let level: Int
  var size: CGFloat = 10
  var body: some View {
    HStack(spacing: 3) {
      ForEach(0..<3, id: \.self) { i in
        RoundedRectangle(cornerRadius: 2)
          .fill(i < level ? Color.woodInk : Color.woodField)
          .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Color.woodInk, lineWidth: 2))
          .frame(width: size, height: size)
      }
    }
    .accessibilityHidden(true)
  }
}

/// The way from this level to the next (the web's `bar`).
struct BadgeBar: View {
  let pct: Int
  var big = false
  var body: some View {
    RoundedRectangle(cornerRadius: 6).fill(Color.woodField)
      .overlay(alignment: .leading) {
        GeometryReader { g in
          Rectangle().fill(Color.woodInk).frame(width: g.size.width * CGFloat(max(0, min(100, pct))) / 100)
        }
      }
      .clipShape(RoundedRectangle(cornerRadius: 6))
      .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.woodInk, lineWidth: 2))
      .frame(height: big ? 16 : 10)
      .accessibilityHidden(true)
  }
}

/// The Badges sheet (the web's `openBadges`): "Badges" with DONE, "8 of 63 levels · 7 of
/// 21 badges started", then each family's badges; a badge opens on its own, with BADGES
/// back. `start` opens on that badge.
struct BadgesSheet: View {
  let board: BadgeBoard
  let close: () -> Void
  @State var shown: String?

  init(board: BadgeBoard, start: String? = nil, close: @escaping () -> Void) {
    self.board = board
    self.close = close
    _shown = State(initialValue: start.flatMap { board.badge($0) == nil ? nil : $0 })
  }

  var body: some View {
    CardScreen(width: 480) {
      if let id = shown, let b = board.badge(id) {
        VStack(alignment: .leading, spacing: 12) {
          QuietButton(BadgeWords.back) { shown = nil }.accessibilityIdentifier("badges-back")
          BadgeDetail(badge: b)
        }
      } else {
        list
      }
    } buttons: {
      EmptyView()
    }
    .presentationBackground(.clear)
  }

  private var list: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .firstTextBaseline) {
        Text(BadgeWords.title).cardTitle()
        Spacer(minLength: 8)
        QuietButton(BadgeWords.done, action: close).accessibilityIdentifier("badges-done")
      }
      Text(
        "\(BadgeWords.levels(board.levels, of: board.of)) · \(BadgeWords.started(board.started, of: board.badges.count))"
      )
      .font(bodyFont(15)).foregroundStyle(Color.woodMuted).fixedSize(horizontal: false, vertical: true)
      .accessibilityIdentifier("badges-summary")
      ForEach(board.families) { f in
        Text(f.name).labelStyle().foregroundStyle(Color.woodInk).padding(.top, 10).padding(.bottom, 2)
          .accessibilityAddTraits(.isHeader)
        ForEach(f.badges) { b in row(b) }
      }
    }
  }

  private func row(_ b: BoardBadge) -> some View {
    let p = BadgeBoard.progress(b)
    return Button {
      shown = b.id
    } label: {
      HStack(spacing: 12) {
        BadgeCoin(badge: b.id, level: b.level, size: 52)
        VStack(alignment: .leading, spacing: 5) {
          HStack(spacing: 8) {
            Text(b.name).font(bodyFont(15, .bold)).frame(maxWidth: .infinity, alignment: .leading)
            BadgePips(level: b.level)
          }
          BadgeBar(pct: p.pct)
          Text(p.toNext ?? "\(BadgeWords.count(b.id, b.count)) · \(BadgeWords.allThree.lowercased())")
            .font(bodyFont(14)).foregroundStyle(Color.woodMuted)
        }
      }
      .foregroundStyle(Color.woodInk)
      .padding(.vertical, 8)
      .overlay(alignment: .bottom) { Rule() }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(b.name), \(BadgeWords.level(b.level))")
    .accessibilityValue(p.toNext ?? BadgeWords.allThree)
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("badges-item-\(b.id)")
  }
}

/// One badge (the web's `detail`): its coin at 148, name, words, pips, level, the way to
/// the next level with the counts, and each level with what it takes and when it came.
struct BadgeDetail: View {
  let badge: BoardBadge
  var body: some View {
    let b = badge
    let p = BadgeBoard.progress(b)
    VStack(spacing: 12) {
      BadgeCoin(badge: b.id, level: b.level, size: 148)
      Text(b.name).cardTitle().multilineTextAlignment(.center)
      if let words = b.words { Text(words).font(bodyFont(16)).multilineTextAlignment(.center) }
      BadgePips(level: b.level, size: 14)
      Text(BadgeWords.level(b.level)).font(displayFont(24, relativeTo: .title2))
      VStack(alignment: .leading, spacing: 6) {
        if b.level < 3 { BadgeBar(pct: p.pct, big: true) }
        HStack {
          (Text("\(b.count)").bold() + Text(String(BadgeWords.count(b.id, b.count).drop { $0.isNumber })))
          Spacer(minLength: 8)
          Text(p.more ?? BadgeWords.allThree).foregroundStyle(Color.woodMuted)
        }
        .font(bodyFont(14))
      }
      .frame(maxWidth: .infinity)
      VStack(spacing: 0) {
        ForEach(Array(Badges.levels.enumerated()), id: \.offset) { i, name in
          let got = b.level > i
          HStack(spacing: 10) {
            (Text(Badges.levelNames[name] ?? name).bold()
              + Text(b.levels[i].map { " · \(BadgeWords.count(b.id, $0))" } ?? ""))
            Spacer(minLength: 8)
            Text(got ? BadgeWords.reachedOn(b.earned[name]) : BadgeWords.notYet)
          }
          .font(bodyFont(15))
          .foregroundStyle(got ? Color.woodInk : Color.woodMuted)
          .padding(.vertical, 10)
          .overlay(alignment: .bottom) { if i < 2 { Rule() } }
        }
      }
      .padding(.top, 8)
    }
    .frame(maxWidth: .infinity)
    .foregroundStyle(Color.woodInk)
    .accessibilityIdentifier("badge-detail-\(b.id)")
  }
}

/// The profile's BADGES row (the web's `badgesRow`): "N of 63 levels", the four newest
/// coins (each opens its badge), then ALL BADGES. Signed in, while badges are on.
struct BadgesRow: View {
  let model: GameModel
  @State private var mine: MyBadges?
  @State private var open: Opened?

  struct Opened: Identifiable {
    let start: String?
    var id: String { start ?? "" }
  }

  var body: some View {
    Group {
      if model.badgesShown, model.account.account != nil, let mine, let list = BadgeDefs.current {
        let board = BadgeBoard(list: list, known: mine.known, earned: mine.earned)
        content(board)
          .fullScreenCover(item: $open) { o in BadgesSheet(board: board, start: o.start) { open = nil } }
      }
    }
    .task(id: model.account.account?.id) {
      guard model.badgesShown, model.account.account != nil else { return }
      mine = try? await BadgeCalls(send: model.account.api.sendCall).mine()
      #if targetEnvironment(simulator)
        if let review = BadgesReview.mine() { mine = review }
      #endif
    }
  }

  private func content(_ board: BadgeBoard) -> some View {
    let newest = board.newest(4)
    return VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline) {
        Text(BadgeWords.row).labelStyle().foregroundStyle(Color.woodInk)
        Spacer(minLength: 8)
        Text(BadgeWords.levels(board.levels, of: board.of)).font(bodyFont(14)).foregroundStyle(Color.woodMuted)
          .accessibilityIdentifier("account-levels")
      }
      if newest.isEmpty {
        Text(BadgeWords.none).helperText()
      } else {
        HStack(alignment: .top, spacing: 8) {
          ForEach(newest) { b in
            Button {
              open = Opened(start: b.id)
            } label: {
              VStack(spacing: 4) {
                BadgeCoin(badge: b.id, level: b.level, size: 62)
                Text(b.name).font(bodyFont(14, .bold)).multilineTextAlignment(.center)
                  .fixedSize(horizontal: false, vertical: true)
                Text(BadgeWords.level(b.level)).font(bodyFont(14)).foregroundStyle(Color.woodMuted)
              }
              .foregroundStyle(Color.woodInk)
              .frame(maxWidth: .infinity)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(b.name), \(BadgeWords.level(b.level))")
            .accessibilityAddTraits(.isButton)
          }
          ForEach(newest.count..<4, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
        }
      }
      QuietButton(BadgeWords.all) { open = Opened(start: nil) }.accessibilityIdentifier("badges-all")
    }
    .padding(.vertical, 12)
  }
}

#if targetEnvironment(simulator)
  /// The review pictures' badges (simulator only, BADGES_REVIEW=1): the board's example
  /// player, 25 doubles at Club, 3 triples, 9 played, 4 wins and a run of 2.
  enum BadgesReview {
    static var on: Bool { ProcessInfo.processInfo.environment["BADGES_REVIEW"] != nil }
    static func mine() -> MyBadges? {
      guard on else { return nil }
      return MyBadges(
        known: [
          "double": BadgeCount(25, 2), "triple": BadgeCount(3, 1), "played": BadgeCount(9, 1),
          "winner": BadgeCount(4, 1), "winStreak": BadgeCount(2, 0),
        ],
        levels: 5, adornment: 0,
        earned: [
          "double": ["beginner": 1_763_683_200, "club": 1_765_000_000], "triple": ["beginner": 1_764_000_000],
          "played": ["beginner": 1_763_000_000], "winner": ["beginner": 1_764_500_000],
        ])
    }
  }
#endif
