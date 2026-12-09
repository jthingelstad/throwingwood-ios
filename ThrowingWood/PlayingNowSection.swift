import KubbPitch
import KubbRenderer
import SwiftUI

/// Playing now, where the online entry is (Throwing Wood 2.1, the web's
/// src/ui/playing-now.js, its words and rules): the house pitches first (OPEN goes to the
/// copy the list names), then open games to join and games under way to watch. One look
/// at the pitch server's `/open` every 30 s while the screen shows and the app is in
/// front. A pitch server that sends none of 2.1's sections gets the older Open games
/// list, as before. Never a name, a member id or a place.
struct PlayingNowSection: View {
  let model: GameModel
  @Environment(\.scenePhase) private var phase
  @State private var list: OpenList?
  @State private var failed = false
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Divider().padding(.vertical, 4)
      if let list, list.isPlayingNow {
        playingNow(list)
      } else {
        older(list)
      }
    }
    .task(id: phase) {
      guard phase == .active else { return }
      while !Task.isCancelled {
        await look()
        do { try await Task.sleep(for: OpenGames.every) } catch { return }
      }
    }
  }

  @ViewBuilder private func playingNow(_ list: OpenList) -> some View {
    Text(PlayingNow.title).font(displayFont(28))
    if let house = list.house, !house.isEmpty {
      Text(PlayingNow.houseTitle).font(displayFont(22, relativeTo: .title3))
      Text(PlayingNow.houseLead).font(.subheadline).fixedSize(horizontal: false, vertical: true)
      let names = houseNames
      ForEach(house) { h in
        row(PlayingNow.line(h, name: names[h.level])) {
          Button(PlayingNow.open) { open(h.pitch, observe: false) }.buttonStyle(WoodButton(accent: true))
        }
      }
    }
    if let join = list.join {
      Text(PlayingNow.joinTitle).font(displayFont(22, relativeTo: .title3))
      if join.isEmpty { Text(PlayingNow.joinNone).font(.subheadline) }
      ForEach(join) { g in
        row(PlayingNow.joinLine(g)) {
          Button(PlayingNow.join) { open(g.pitch, observe: false) }.buttonStyle(WoodButton())
        }
      }
    }
    if let watch = list.watch {
      Text(PlayingNow.watchTitle).font(displayFont(22, relativeTo: .title3))
      if watch.isEmpty { Text(PlayingNow.watchNone).font(.subheadline) }
      ForEach(watch) { g in
        row(PlayingNow.watchLine(g)) {
          QuietButton(PlayingNow.watch) { open(g.pitch, observe: true) }
        }
      }
    }
  }

  /// The older list (a pitch server before 2.1, or its switches off): the web's
  /// public/js/open-games.js, JOIN and WATCH on each row.
  @ViewBuilder private func older(_ list: OpenList?) -> some View {
    Text(OpenGames.title).font(displayFont(28))
    Text(OpenGames.intro).font(.subheadline)
    if let status = olderStatus(list) { Text(status).font(.subheadline.bold()) }
    ForEach(list?.games ?? []) { g in
      VStack(alignment: .leading, spacing: 6) {
        Text(OpenGames.line(g, now: list?.now ?? 0)).font(.subheadline)
        HStack {
          Button("JOIN") { open(g.pitch, observe: false) }.buttonStyle(WoodButton(accent: true))
          Button("WATCH") { open(g.pitch, observe: true) }.buttonStyle(WoodButton())
        }
      }
      .accessibilityElement(children: .contain)
      .padding(.bottom, 8)
    }
  }
  private func olderStatus(_ list: OpenList?) -> String? {
    if failed && list == nil { return OpenGames.failed }
    guard let list else { return OpenGames.looking }
    return list.games.isEmpty ? OpenGames.empty : nil
  }

  /// One row: its words, then its button at the right (one group to VoiceOver).
  private func row(_ text: String, @ViewBuilder _ act: () -> some View) -> some View {
    HStack(spacing: 8) {
      Text(text).font(bodyFont(15)).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 4)
      act()
    }
    .accessibilityElement(children: .contain)
    .padding(.vertical, 2)
  }

  /// The house pitches' names, the newest engine's (`pitch.houseNames`).
  private var houseNames: [String: String] {
    guard let engine = model.pitch?.names.engine else { return [:] }
    return PitchNaming.houseNames(engine)
  }

  private func look() async {
    do {
      list = try await PitchAPI.openGames(
        server: PitchConfiguration.server(from: model.settings), appVersion: GameModel.version)
      failed = false
    } catch {
      // a list already shown stays; before one, the screen says it could not be loaded
      failed = true
      if list?.isPlayingNow != true { list = nil }
    }
  }
  private func open(_ code: String, observe: Bool) {
    guard let link = PitchLink(code) else { return }
    model.join(link.observing(observe))
  }
}
