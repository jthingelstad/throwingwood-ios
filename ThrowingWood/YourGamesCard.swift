import KubbRenderer
import SwiftUI

/// Your online games (`OnlineGames`; the web's #games on the game's home): every game
/// this device played on a pitch, newest first, each with WATCH (the web's replay
/// of it in a Safari sheet) and SHARE (its own link, play.throwingwood.com/p/<code>#<n>). Kept on the device only.
struct YourGamesSection: View {
  let model: GameModel
  @State private var games: [OnlineGame] = []
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(OnlineGameWords.title).cardTitle()
      Text(OnlineGameWords.intro).fixedSize(horizontal: false, vertical: true)
      if games.isEmpty { Text(OnlineGameWords.empty).font(.subheadline.bold()) }
      ForEach(games) { g in
        VStack(alignment: .leading, spacing: 6) {
          Text(OnlineGameWords.teams(g, passes: passes)).font(bodyFont(17, .bold))
          Text("\(g.at.dayAndTime) · \(OnlineGameWords.result(g))").font(.subheadline)
          HStack {
            Button("REPLAY") { model.openGame(code: g.code, n: g.n) }
            ShareLink(item: g.url) { Label("SHARE", systemImage: "square.and.arrow.up") }
          }.buttonStyle(WoodButton())
        }
        .accessibilityElement(children: .contain)
        .padding(.bottom, 8)
      }
    }
    .onAppear { games = OnlineGames.list() }
  }
  private func passes(_ t: String) -> Bool { model.offline?.names.teamPasses(t, players: 1) ?? false }
}

extension Int {
  /// ms since 1970 as "Dec 4, 6:02 PM" in the device's own format.
  fileprivate var dayAndTime: String {
    Date(timeIntervalSince1970: Double(self) / 1000).formatted(
      .dateTime.month(.abbreviated).day().hour().minute())
  }
}

/// Your games from Pick a pitch's foot (web 3.0.4, 3.0.9): a pushed page, back to the list.
struct YourGamesPage: View {
  let model: GameModel
  var body: some View {
    ScrollView {
      YourGamesSection(model: model)
        .padding(.horizontal, PickLayout.side)
        .padding(.vertical, 12)
        .frame(maxWidth: PickLayout.width, alignment: .leading)
        .frame(maxWidth: .infinity)
    }
    .background(Color.woodPaper.ignoresSafeArea())
  }
}
