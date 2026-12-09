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
  /// Pitches near me (2.1): the device's point once the player gave it, the list, and
  /// what the box says.
  @State private var here: PitchPoint?
  @State private var near: [NearPitch] = []
  @State private var nearHow = ""
  @State private var nearSaid = ""
  @State private var locating = false
  /// The last near search could not reach the api: the 30 s look asks again (Codex).
  @State private var nearFailed = false
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Divider().padding(.vertical, 4)
      // 2.1's sections only while versions.json's `social.pitches` is on
      if let list, list.isPlayingNow, model.socialOn(.pitches) {
        playingNow(list)
      } else {
        older(list)
      }
      if model.socialOn(.pitches), model.account.isOn {
        nearBox
        // the web's order: near me, then the pitches you watch, each with OPEN and STOP
        // (auto-watch: every pitch played on is watched, so STOP must be on home too)
        WatchingSection(model: model)
      }
    }
    .task(id: model.account.signedIn) { await lookNear() }
    .task(id: phase) {
      guard phase == .active else { return }
      while !Task.isCancelled {
        await look()
        if nearFailed { await lookNear() }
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

  /// Pitches near me (the web's playing-now.js): listed pitches nearest the device's
  /// point (asked only on USE MY LOCATION, or used at once when already allowed), else
  /// nearest the signed-in card's city; with neither, USE MY LOCATION alone.
  @ViewBuilder private var nearBox: some View {
    Text(PlaceWords.nearTitle).font(displayFont(22, relativeTo: .title3))
    Text(PlaceWords.nearLead).font(.subheadline).fixedSize(horizontal: false, vertical: true)
    if !nearHow.isEmpty { Text(nearHow).font(.subheadline) }
    ForEach(near) { p in
      row([p.name ?? PlayingNow.aPitch, PlaceWords.nearLine(p)].joined(separator: " · ")) {
        Button(PlayingNow.open) { open(p.code, observe: false) }.buttonStyle(WoodButton())
      }
    }
    if !nearSaid.isEmpty { Text(nearSaid).font(.subheadline).fixedSize(horizontal: false, vertical: true) }
    if here == nil {
      Button(PlaceWords.nearUse) { useHere() }.buttonStyle(WoodButton()).disabled(locating)
    }
  }

  private func useHere() {
    locating = true
    Task { @MainActor in
      defer { locating = false }
      do {
        here = try await DeviceLocation.shared.locate()
        await lookNear()
      } catch {
        nearSaid = (error as? PitchError)?.code == "denied" ? PlaceWords.nearDenied : PlaceWords.nearNoFix
      }
    }
  }

  private func lookNear() async {
    guard model.socialOn(.pitches), model.account.isOn else { return }
    // already allowed on this device: no question, its point
    if here == nil, DeviceLocation.shared.allowed { here = try? await DeviceLocation.shared.locate() }
    guard here != nil || model.account.signedIn else {
      near = []
      nearHow = ""
      nearSaid = PlaceWords.nearAsk
      return
    }
    do {
      near = try await model.account.api.near(here)
      nearFailed = false
      nearHow = here != nil ? PlaceWords.nearByHere : PlaceWords.nearByCity
      nearSaid = near.isEmpty ? PlaceWords.nearNone : ""
    } catch {
      near = []
      nearHow = ""
      let code = (error as? PitchError)?.code
      let asks = code == "bad-place" || code == "signed-out"
      nearFailed = !asks
      nearSaid = asks ? PlaceWords.nearAsk : PlaceWords.offline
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
      if list?.isPlayingNow != true || !model.socialOn(.pitches) { list = nil }
    }
  }
  private func open(_ code: String, observe: Bool) {
    guard let link = PitchLink(code) else { return }
    model.join(link.observing(observe))
  }
}
