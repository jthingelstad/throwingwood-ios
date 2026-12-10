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
  /// The last load found no connection (the States board's offline line).
  @State private var offline = false
  /// When the list shown was loaded: a failed reload keeps it, dimmed, with this time.
  @State private var loadedAt: Date?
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
      // 2.1's sections only while versions.json's `social.pitches` is on; before the
      // first answer, the States board's grey rows (never the old "Looking for games")
      if model.socialOn(.pitches), list == nil || list?.isPlayingNow == true {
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

  @ViewBuilder private func playingNow(_ list: OpenList?) -> some View {
    let state = PlayingNow.listState(list, failed: failed, online: !offline)
    Text(PlayingNow.title).font(displayFont(28))
    switch state {
    case .loading: ghostRows
    case .offline: stateLine(PlayingNow.offlineNow, again: true)
    case .failed: stateLine(PlayingNow.offline, again: true)
    case .stale: stateLine(loadedAt.map(PlayingNow.staleSince) ?? PlayingNow.offline, again: true)
    case .empty, .list: EmptyView()
    }
    if let list {
      sections(list, empty: state == .empty).opacity(state == .stale ? 0.5 : 1)
    }
  }

  /// Three grey rows the shape of real ones while the first answer is out.
  private var ghostRows: some View {
    VStack(alignment: .leading, spacing: 10) {
      ForEach(0..<3, id: \.self) { _ in
        RoundedRectangle(cornerRadius: TW.controlRadius).fill(Color.woodMuted.opacity(0.18))
          .frame(height: TW.touch)
      }
    }
    .accessibilityElement()
    .accessibilityLabel(PlayingNow.looking)
    .accessibilityAddTraits(.updatesFrequently)
  }

  /// One line, one way on (the States board): what happened, then TRY AGAIN.
  private func stateLine(_ text: String, again: Bool) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(text).font(bodyFont(15)).fixedSize(horizontal: false, vertical: true)
      if again { Button(PlayingNow.tryAgain) { Task { await look() } }.buttonStyle(WoodButton()) }
    }
    .accessibilityElement(children: .contain)
  }

  @ViewBuilder private func sections(_ list: OpenList, empty: Bool) -> some View {
    if let house = list.house, !house.isEmpty {
      Text(PlayingNow.houseTitle).font(displayFont(22, relativeTo: .title3))
      Text(PlayingNow.houseLead).font(.subheadline).fixedSize(horizontal: false, vertical: true)
      let names = houseNames
      ForEach(house) { h in
        let last = h.id == house.last?.id
        // house pitches stay on the day (Jamie, 2026-12-09)
        row(PlayingNow.line(h, name: names[h.level]), last: last, scene: "day") {
          // JOIN, to play (the Words board: OPEN before on house pitch rows)
          Button(PlayingNow.join) { open(h.pitch, observe: false) }.buttonStyle(WoodButton(accent: true))
        }
      }
    }
    if empty {
      // nobody on a pitch to join or watch: the house pitches above still show
      Text(PlayingNow.nobodyOn).font(bodyFont(15)).fixedSize(horizontal: false, vertical: true)
      Button(PlayingNow.startPitch) { model.enter(.fresh(), create: true) }.buttonStyle(WoodButton(accent: true))
    } else if let join = list.join {
      Text(PlayingNow.joinTitle).font(displayFont(22, relativeTo: .title3))
      if join.isEmpty { Text(PlayingNow.joinNone).font(.subheadline) }
      ForEach(join) { g in
        let last = g.id == join.last?.id
        row(PlayingNow.joinLine(g), last: last, scene: g.scene, pin: g.pin) {
          Button(PlayingNow.join) { open(g.pitch, observe: false) }.buttonStyle(WoodButton())
        }
      }
    }
    if !empty, let watch = list.watch {
      Text(PlayingNow.watchTitle).font(displayFont(22, relativeTo: .title3))
      if watch.isEmpty { Text(PlayingNow.watchNone).font(.subheadline) }
      ForEach(watch) { g in
        let last = g.id == watch.last?.id
        row(PlayingNow.watchLine(g), last: last, scene: g.scene, pin: g.pin) {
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
      let last = p.id == near.last?.id
      row([p.name ?? PlayingNow.aPitch, PlaceWords.nearLine(p)].joined(separator: " · "), last: last) {
        Button(PlayingNow.open) { open(p.code, observe: false) }.buttonStyle(WoodButton())
      }
    }
    if !nearSaid.isEmpty { Text(nearSaid).font(.subheadline).fixedSize(horizontal: false, vertical: true) }
    if nearSaid == PlaceWords.nearNone {
      // the States board's way on: a pitch of your own, then set its place
      Button(PlayingNow.startPitch) { model.enter(.fresh(), create: true) }.buttonStyle(WoodButton())
    }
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
  /// A row of a list (the web's `.find-row`): a hairline under it but the last
  /// (2.1.2 "Fewer boxes").
  /// A pitch whose scene is known shows its picture first and its name before the words
  /// (2.1.2, scene first; the web's playing-now.js `row`).
  private func row(
    _ text: String, last: Bool = false, scene: String? = nil, pin: Bool = false,
    @ViewBuilder _ act: () -> some View
  ) -> some View {
    let known = scene.flatMap { id in SceneID.catalogue.first { $0.id == id && SceneWords.info[id] != nil } }
    return HStack(spacing: 8) {
      if let known, let scenery = model.pitch?.scene.scenery {
        ScenePostcard(scenery: scenery, id: known.id)
          .frame(width: 64, height: 37)
          .clipShape(RoundedRectangle(cornerRadius: 4))
      }
      let line = known.map { "\($0.name) · \(text)" } ?? text
      // a pitch with a PIN: its lock and " · PIN" after the line (2.1.2, the web's row)
      (pin ? Text(line) + Text(" · ") + Text(Image(systemName: "lock.fill")) + Text(" " + PinWords.playingNow) : Text(line))
        .font(bodyFont(15)).fixedSize(horizontal: false, vertical: true)
        .accessibilityLabel(pin ? "\(line) · \(PinWords.playingNow)" : line)
      Spacer(minLength: 4)
      act()
    }
    .accessibilityElement(children: .contain)
    .hairlineRow(last: last)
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
      offline = false
      loadedAt = Date()
    } catch {
      // a list already shown stays, dimmed with its time; before one, the screen says
      // it could not be loaded, or that the device is offline
      failed = true
      offline = (error as? PitchError)?.code == "offline"
      if list?.isPlayingNow != true || !model.socialOn(.pitches) { list = nil }
    }
  }
  private func open(_ code: String, observe: Bool) {
    guard let link = PitchLink(code) else { return }
    model.join(link.observing(observe))
  }
}
