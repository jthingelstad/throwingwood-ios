import KubbPitch
import KubbRenderer
import SwiftUI

@MainActor @Observable final class VisionOnline {
  static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
  private let updates = UpdateCheck(url: PitchEndpoints.versions, app: version)
  private var request: Task<Void, Never>?
  private(set) var connection: OnlinePitch?
  private(set) var finished: PitchSession?
  private(set) var connecting = false
  var active = true
  var showing = false
  var input = ""
  var notice = ""

  func enter(_ link: PitchLink, create: Bool, solo: PitchSession) {
    request?.cancel()
    showing = true
    connecting = true
    notice = ""
    let previous = connection
    connection = nil
    finished = nil
    request = Task {
      await previous?.leave()
      await updates.ask()
      guard !Task.isCancelled else { return }
      defer { connecting = false }
      guard !updates.state.blocksOnline else {
        notice = "Update Throwing Wood to play online."
        return
      }
      do {
        let game = try OnlinePitch(
          url: PitchEndpoints.server, link: link, create: create,
          name: PlayerName.load(.standard, names: solo.names), appVersion: Self.version,
          api: PitchAPI(base: PitchEndpoints.api, appVersion: Self.version),
          identities: KeychainPitchIdentities.shared, reveals: KeychainPitchReveals.shared)
        connection = game
        if active { game.connect() }
      } catch { notice = error.localizedDescription }
    }
  }

  func openFinishedMatch() {
    guard let kept = connection?.sealedReplay, let snapshot = kept.snap else {
      notice = "The finished match is unavailable."
      return
    }
    do {
      let board = try PitchSession(appVersion: Self.version)
      try board.restoreFromOutside(snapshot, replay: kept.raw, engine: kept.engine)
      board.dismissHandoff()
      guard board.need?.winner != nil else { throw PitchError("not-over") }
      finished = board
    } catch is OldMatch { notice = VersionWords.oldMatch }
    catch { notice = "Cannot show this match." }
  }

  func leave() {
    request?.cancel()
    let game = connection
    connection = nil
    finished = nil
    showing = false
    connecting = false
    notice = ""
    Task { await game?.leave() }
  }
}

struct VisionLobby: View {
  @Bindable var online: VisionOnline
  let solo: PitchSession
  @State private var busy = false

  var body: some View {
    VStack {
      if let game = online.connection {
        HStack {
          Text(game.link.code).font(.headline).accessibilityLabel("Pitch \(game.link.code)")
          ShareLink("Share pitch", item: game.link.url)
          Button("Leave pitch") { online.leave() }
        }
        if game.stage == .lobby {
          HStack(alignment: .top) {
            team("A", game: game)
            team("B", game: game)
          }
          if let line = game.engineLine { Text(line) }
          if game.isHost && !game.observing {
            Button("Start match") {
              run { _ = try await game.start(seed: Int.random(in: 1...0x7fffffff), at: MatchClock.start().json) }
            }.disabled(!game.canStart || busy)
          }
        } else {
          Text(status(game))
          if game.stage == .outOfStep && game.isHost {
            Button("New match") { run { try await game.rematch() } }.disabled(busy)
          }
        }
        if !game.note.isEmpty { Text(game.note) }
      } else {
        HStack {
          TextField("Pitch code or link", text: $online.input)
            .textInputAutocapitalization(.never).autocorrectionDisabled().frame(width: 250)
          Button("Join") { join(watching: false) }
          Button("Watch") { join(watching: true) }
        }.disabled(online.connecting)
        HStack {
          Button("Create pitch") { online.enter(.fresh(), create: true, solo: solo) }.disabled(online.connecting)
          Button("Back to game") { online.leave() }
          if online.connecting { ProgressView() }
        }
      }
      if !online.notice.isEmpty { Text(online.notice) }
    }
  }

  private func team(_ side: String, game: OnlinePitch) -> some View {
    VStack {
      Text(game.teamNames[side] ?? "Team \(side)").font(.headline)
      ForEach(game.players(side)) { entry in
        if let member = entry.member { Text(member.name + (member.you ? " (you)" : "")) }
        if let seat = entry.seat { Text(seat.name + " (computer)") }
      }
      if !game.observing {
        Button("Join team \(side)") { run { try await game.team(side) } }
        if game.isHost {
          Button("Add computer to \(side)") { run { try await game.addComputer(side) } }
        }
      }
    }.disabled(busy)
  }

  private func join(watching: Bool) {
    guard let link = PitchLink(online.input) else {
      online.notice = "Enter a Throwing Wood pitch code or link."
      return
    }
    online.enter(link.observing(watching || link.observe), create: false, solo: solo)
  }

  private func run(_ action: @escaping @MainActor () async throws -> Void) {
    guard !busy else { return }
    busy = true
    Task {
      defer { busy = false }
      do { try await action() } catch { online.notice = error.localizedDescription }
    }
  }

  private func status(_ game: OnlinePitch) -> String {
    switch game.stage {
    case .connecting: "Connecting to pitch…"
    case .reconnecting: "Reconnecting…"
    case .unreachable: "Cannot reach the pitch. Reconnecting…"
    case .notFound, .noGame: "No game here."
    case .full: "This pitch is full."
    case .replaced: "This player joined from another device."
    case .kicked: "Taken off this pitch."
    case .update: UpdateWords.onlineTitle + "."
    case .sealed: "This link holds a recorded match."
    case .namesRefused: "Cannot show this match."
    case .sceneUnavailable(let scene): "This pitch uses an unavailable scene (\(scene))."
    case .outOfStep: game.outOfStepLine
    case .lobby, .match: ""
    }
  }
}
