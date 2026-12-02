import KubbRenderer
import RealityKit
import SwiftUI

@main
struct ThrowingWoodVisionApp: App {
  @State private var match = VisionMatch()
  var body: some SwiftUI.Scene {
    Window("Throwing Wood", id: "park") { ParkView(match: match, immersive: false) }
      .windowStyle(.volumetric)
      .defaultSize(width: 0.85, height: 0.55, depth: 0.92, in: .meters)
    ImmersiveSpace(id: "tracked-throw") {
      ParkView(match: match, immersive: true)
    }
    .immersionStyle(selection: .constant(.mixed), in: .mixed)
  }
}

private struct ParkView: View {
  @Bindable var match: VisionMatch
  let immersive: Bool
  @Environment(\.dismissWindow) private var dismissWindow
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openImmersiveSpace) private var openSpace
  @Environment(\.dismissImmersiveSpace) private var dismissSpace
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  private var solo: PitchSession? { match.solo }
  private var online: VisionOnline { match.online }
  @State private var pendingLink: PitchLink?
  private var pitch: PitchSession? { match.pitch }
  private var onPitch: Bool { !online.showing || online.connection?.stage == .match || online.finished != nil }
  private var mayAct: Bool { phase == .active && !match.switching && match.replay == nil && message == nil && !setup && !choosingPractice && sheet == nil && !confirmingResignation && online.finished == nil && onPitch && (online.connection.map { !$0.observing && $0.board.acceptsInput } ?? true) }
  private var board: SpatialPitch { match.tabletop }
  @State private var setup = false
  @State private var choosingPractice = false
  @State private var confirmingResignation = false
  @State private var selections: [String: String] = [:]
  @State private var sheet: ScoreSheet?
  @State private var message: String?
  @State private var choosingStance = false

  @AppStorage("vision.directThrow") private var direct = false
  private var tableWood: DirectWood { match.tableWood }
  @State private var tableFrame = Entity()
  private var tableGuide: DirectFlightGuide { match.tableGuide }
  @State private var tableStroke = VisionDirectStroke(travel: 0.14, tabletop: true)
  @State private var tableOffset = SIMD3<Float>.zero
  @State private var tableTracking = false
  @State private var tableContact: UInt64?
  @GestureState private var tableDragging = false

  @State private var pull: CGFloat?
  @GestureState private var pulling = false
  private var ownsGame: Bool { match.atLine == immersive }

  var body: some View {
    presentation
    .onChange(of: direct) { if ownsGame { suspendThrow() } }
    .onChange(of: choosingStance) { if ownsGame { suspendThrow() } }
    .onChange(of: mayAct) { if ownsGame && !mayAct { suspendThrow() } }
    .onOpenURL { receiveLink($0) }
    .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
      if let url = activity.webpageURL { receiveLink(url) }
    }
    .onChange(of: online.connection?.stage) {
      guard ownsGame else { return }
      if online.connection?.stage == .sealed { online.openFinishedMatch() }
    }
    .onChange(of: pitch.map(ObjectIdentifier.init)) {
      guard ownsGame else { return }
      do { try attachBoard() } catch { message = error.localizedDescription }
    }
    .onDisappear {
      if ownsGame {
        match.cancel()
        if immersive {
          match.replay = nil
          openWindow(id: "park")
          match.atLine = false
        } else { online.connection?.background() }
      }
    }
    .task(id: ownsGame ? phase : nil) {
      guard ownsGame else { return }
      online.active = phase == .active
      guard online.active else {
        match.lineBoard?.closeTournament()
        if let replay = match.replay { replay.pause(); return }
        pull = nil
        match.cancel()
        change { try $0.cancelInput() }
        if let connection = online.connection { connection.background() }
        else { change { try $0.finishFlight() } }
        return
      }
      do {
        online.connection?.connect()
        if solo == nil {
          let game = try PitchSession(appVersion: VisionOnline.version)
          if let snapshot = try soloSave.read() {
            try game.restore(snapshot, save: soloSave)
          } else {
            try load(.throwLine, on: game)
          }
          try await board.prepareSound()
          match.solo = game
          if let link = pendingLink {
            pendingLink = nil
            online.enter(link, create: false, solo: game)
          }
        }
        try attachBoard()
        let clock = ContinuousClock()
        var last = clock.now
        while !Task.isCancelled {
          let now = clock.now
          let elapsed = (now - last).components
          last = now
          let dt = Double(elapsed.seconds) + Double(elapsed.attoseconds) * 1e-18
          if let replay = match.replay {
            if immersive, let board = match.lineBoard,
               replay.advance(dt, feedback: { board.feedback($0, scene: replay.scene) }) {
              try board.update(replay.scene)
            }
            try await Task.sleep(for: .milliseconds(16))
            continue
          }
          guard let pitch else { return }
          if pitch.reduceMotion != reduceMotion {
            pitch.reduceMotion = reduceMotion
            try match.refresh()
          }
          let moved: Bool
          if online.finished != nil { moved = false }
          else if let connection = online.connection { moved = try connection.tick(dt) }
          else { moved = onPitch ? try pitch.tick(dt) : false }
          if immersive, onPitch, online.finished == nil {
            match.lineBoard?.tickTournament(session: pitch, dt: dt)
          } else if immersive { match.lineBoard?.closeTournament() }
          if moved {
            try match.refresh()
          }
          try await Task.sleep(for: .milliseconds(16))
        }
      } catch is CancellationError {
      } catch { message = String(describing: error) }
    }
  }

  @ViewBuilder private var presentation: some View {
    let _ = match.revision
    if immersive {
      ThrowingLine(match: match, mayThrow: mayAct && pitch?.canAim == true,
                   direct: direct, target: target, controls: { controls })
        .preferredSurroundingsEffect(match.replay == nil && pitch?.scene.look == "night" ? .systemDark : nil)
    } else {
      RealityView { content in
        content.add(board.root)
        board.root.addChild(tableGuide.root)
        content.add(tableFrame)
        tableFrame.addChild(tableWood.root)
        tableWood.root.position = [0.24, 0.09, 0.26]
        board.root.scale = .init(repeating: 0.102)
        board.root.orientation = .init(angle: 0.48, axis: [1, 0, 0])
      } update: { _ in
        let active = tableContact != nil && tableContact == match.currentDraw
        tableWood.update(pitch: pitch, offset: active ? tableOffset : .zero, scale: 0.4,
                         direct: direct, armed: active && tableStroke.armed, lean: tableStroke.lean, bend: tableStroke.bend,
                         tabletop: true, visible: direct && mayAct && pitch?.canAim == true && !choosingStance)
        tableGuide.update(direct && active ? match.spatialPreview(tableStroke) : [], look: match.pitch?.scene.look)
      }
      .accessibilityIdentifier("tabletop-pitch")
      .gesture(tabletopThrow, isEnabled: direct && mayAct && pitch?.canAim == true && !choosingStance)
      .simultaneousGesture(SpatialTapGesture().targetedToAnyEntity().onEnded { tap in
        guard tap.entity.name == "Pitch", !direct || choosingStance || pitch?.canAim != true else { return }
        target(tap.convert(tap.location3D, from: .local, to: board.root))
      })
      .onChange(of: tableDragging) {
        if !tableDragging && tableTracking { resetTableContact() }
      }
      .ornament(attachmentAnchor: .scene(.bottomFront), contentAlignment: .top) {
        controls.padding(18).glassBackgroundEffect()
      }
    }
  }

  private func target(_ point: SIMD3<Float>) {
    guard mayAct, match.currentDraw == nil else { return }
    change { try $0.spatialTarget(point, stance: choosingStance) }
  }


  private var tabletopThrow: some Gesture {
    DragGesture(minimumDistance: 0, coordinateSpace: .global)
      .targetedToEntity(where: .has(InputTargetComponent.self))
      .updating($tableDragging) { _, active, _ in active = true }
      .onChanged { drag in
        if !tableTracking {
          tableTracking = true
          if drag.entity.name == "Pitch" {
            target(drag.convert(drag.startLocation3D, from: .global, to: board.root))
          } else if drag.entity !== tableWood.piece { return }
          guard match.beginDraw() else { return }
          tableContact = match.currentDraw
          tableStroke.start(at: drag.time)
        }
        recordTableContact(drag)
      }
      .onEnded { drag in
        defer { resetTableContact() }
        guard tableContact != nil, tableContact == match.currentDraw, mayAct else { return }
        recordTableContact(drag)
        change { _ in try match.releaseDirect(tableStroke) }
      }
  }

  private func recordTableContact(_ drag: EntityTargetValue<DragGesture.Value>) {
    guard tableContact != nil, tableContact == match.currentDraw else { return }
    let from = drag.convert(drag.startLocation3D, from: .global, to: tableFrame)
    let to = drag.convert(drag.location3D, from: .global, to: tableFrame)
    let offset = to - from
    tableOffset = [max(-0.12, min(0.12, offset.x)), max(-0.13, min(0.13, offset.y)), 0]
    tableStroke.record(offset, at: drag.time)
  }

  private func resetTableContact() {
    if tableContact != nil, tableContact == match.currentDraw { match.cancel() }
    tableContact = nil
    tableTracking = false
    tableOffset = .zero
  }

  @ViewBuilder private var controls: some View {
    let _ = match.revision
    VStack(spacing: 10) {
      if let message {
        Text(message)
        Button("Return to game") { self.message = nil; online.leave() }
      } else if let replay = match.replay {
        if immersive {
          Text(replay.state == .finished ? replay.result : "Recorded shot · ¼ speed").font(.headline)
          #if DEBUG && targetEnvironment(simulator)
          if ProcessInfo.processInfo.environment["VISION_REPLAY_PROBE"] == "1" {
            Text(replay.endHash).accessibilityIdentifier("replay-hash")
          }
          #endif
          Picker("Viewpoint", selection: Bindable(replay).viewpoint) {
            ForEach(SpatialShotReplay.Viewpoint.allCases, id: \.self) { view in Text(view.rawValue).tag(view) }
          }.pickerStyle(.segmented).frame(width: 280)
          HStack {
            switch replay.state {
            case .ready: Button("Play shot") { replay.play() }.disabled(match.lineBoard == nil)
            case .playing: Button("Pause") { replay.pause() }
            case .paused: Button("Resume") { replay.play() }
            case .finished: Button("Replay") { replay.play() }
            }
            Button("Back to game") { leaveReplay() }
          }.disabled(match.switching)
        } else { ProgressView("Opening replay") }
      } else if let sheet {
        VisionScoreSheet(sheet: sheet) { self.sheet = nil }
      } else if choosingPractice, let solo {
        Text("Practice scene").font(.headline)
        let choices = solo.options.rows.first { $0.id == "scene" }?.choices ?? []
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3)) {
          ForEach(choices.filter { $0.count >= 2 }, id: \.self) { choice in
            Button(choice[1]) {
              change { try $0.practice(scene: choice[0]); choosingPractice = false }
            }
          }
        }.frame(width: 440)
        Button("Back") { choosingPractice = false }
      } else if setup, let solo {
        VisionSoloSetup(game: solo, selections: $selections, start: {
          change { game in
            try game.startSolo(name: PlayerName.load(.standard, names: game.names), selections: selections, save: soloSave)
            game.options.keep(selections, in: .standard)
            setup = false
          }
        }, back: { setup = false })
      } else if confirmingResignation {
        Text("Resign this match? The computer wins.")
        HStack {
          Button("Keep playing") { confirmingResignation = false }
          Button("Resign match", role: .destructive) {
            change { game in
              try game.resign()
              confirmingResignation = false
            }
          }
        }
      } else if online.showing, !onPitch, let solo {
        VisionLobby(online: online, solo: solo)
      } else if let pitch {
        HStack {
          Text(SceneID.entry(pitch.scene.look).name).font(.headline)
          Text(status(of: pitch)).accessibilityIdentifier("pitch-status")
          if let connection = online.connection {
            Text((connection.observing || online.finished != nil) ? "Watching" : connection.turnLabel)
            Button("Score sheet", action: showSheet)
            ShareLink("Share pitch", item: connection.link.url)
            if online.finished == nil && connection.isHost && pitch.need?.winner != nil {
              Button("Rematch") {
                Task { do { try await connection.rematch() } catch { message = error.localizedDescription } }
              }
            }
            Button("Leave pitch") { online.leave() }
          } else { soloMenu }
          lineButton
          Toggle("Direct trial", isOn: $direct)
            .toggleStyle(.button)
            .accessibilityIdentifier("direct-trial")
        }
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["VISION_REPLAY_PROBE"] == "1" {
          Text((try? pitch.engine.hash()) ?? "").accessibilityIdentifier("game-hash")
        }
        if ProcessInfo.processInfo.environment["VISION_CONTROL_PROBE"] == "1" {
          Text(pitch.result?.headline ?? "Waiting for result").accessibilityIdentifier("throw-result")
        }
        if ProcessInfo.processInfo.environment["VISION_PITCH_PROBE"] == "1", let game = online.connection {
          Text("\(game.displayedSeqForProbe) \(game.displayedHash)").accessibilityIdentifier("pitch-probe")
        }
        #endif

        if online.connection == nil, pitch.need?.winner != nil, pitch.hasSoloSave {
          HStack {
            Button("Score sheet", action: showSheet)
            Button("Play again") { prepareSetup(pitch) }
          }
        } else if online.connection == nil && pitch.computerTurn {
          Button("Skip computer turn") { change { try $0.skipComputer() } }
        }
        if let handoff = pitch.handoff, mayAct {
          Button("Start \(handoff.toName)’s turn") { change { $0.dismissHandoff() } }
        } else if pitch.canAim && mayAct {
          HStack {
            Picker("Tap pitch to", selection: $choosingStance) {
              Text("Aim").tag(false)
              Text("Stand").tag(true)
            }.pickerStyle(.segmented).frame(width: 174)
            VStack(spacing: 0) {
              Text("Strength").font(.caption)
              Slider(value: $match.strength, in: 0...1)
                .frame(width: 110).accessibilityLabel("Throw strength")
            }
            Button("Throw") {
              guard match.beginDraw() else { return }
              change { _ in try match.release(strength: match.strength) }
            }.buttonStyle(.borderedProminent)
          }
          if direct {
            Text(match.throwHint.isEmpty
              ? (immersive ? "Pinch the wood, draw back, swing forward and open your fingers."
                           : "Pinch the pitch or wood, draw down, then swing up and open your fingers.")
              : match.throwHint)
              .accessibilityIdentifier("direct-hint")
          } else if immersive {
            Text(match.throwHint.isEmpty ? "Grab the wood, pull it toward you, then let go. Or choose Throw." : match.throwHint)
          } else {
            Text(pull == nil ? "Pull down and let go" : "Release to throw")
              .frame(width: 240, height: 48)
              .background(.thinMaterial, in: .capsule)
              .gesture(DragGesture(minimumDistance: 2)
                .updating($pulling) { _, active, _ in active = true }.onChanged { drag in
                if pull == nil { guard match.beginDraw() else { return }; pull = 0 }
                pull = max(pull ?? 0, drag.translation.height)
              }.onEnded { drag in
                let distance = max(pull ?? 0, drag.translation.height)
                pull = nil
                guard distance >= 6 else { match.cancel(); return }
                change { _ in try match.release(strength: min(1, distance / 80)) }
              })
              .onChange(of: pulling) { if !pulling && pull != nil { suspendThrow() } }
          }
        } else if pitch.need?.kind == "raise", pitch.need?.cpu != true, mayAct {
          HStack {
            ForEach(pitch.need?.ends ?? [], id: \.which) { end in
              Button("Raise end \(end.which)") { change { _ = try $0.raise(end: end.which) } }
                .tint(end.which == 1 ? .blue : .orange)
                .disabled(end.ok == false)
            }
          }
        } else if pitch.need?.kind == "punish", pitch.need?.cpu != true, mayAct {
          Text("Tap the pitch to place the kubb.")
          Button("Place kubb") { change { try $0.placePunishment() } }.disabled(pitch.placement?.ok != true)
        }
      } else { ProgressView("Opening Park") }
    }
  }

  private func status(of game: PitchSession) -> String {
    if let winner = game.need?.winner { return "\(winner.winnerName) wins" }
    if game.need?.resignPending != nil && game.togoToThrow { return "Throw your opening baton to finish the match." }
    if let headline = game.result?.headline { return headline }
    if let location = game.railAt { return location }
    switch game.need?.kind {
    case "togo": return "Throw to go"
    case "raise": return "Raise a field kubb"
    case "punish": return "Place the punishment kubb"
    case "throw": return game.need?.setup?.thrower?.name ?? "Throw"
    default: return "Practice"
    }
  }

  private var soloMenu: some View {
    Menu("Play") {
      Button("Play online") {
        change { try $0.cancelInput(); try $0.finishFlight() }
        suspendThrow()
        online.showing = true
      }
      ForEach(Position.allCases, id: \.self) { position in
        Button(position.rawValue) { change { try load(position, on: $0) } }
      }
      Button("Watch the shot") {
        guard !match.switching else { return }
        do {
          let replay = try SpatialShotReplay(snapshot: bundled("ParkSnapshot"), action: bundled("ParkAction"),
                                             appVersion: VisionOnline.version)
          match.lineBoard?.closeTournament()
          match.replayFromTabletop = !immersive
          match.replay = replay
          if immersive {
            suspendThrow()
            try match.refresh()
          } else { switchPresentation() }
        } catch { message = error.localizedDescription }
      }
      Button("Practice") {
        suspendThrow()
        choosingPractice = true
      }
      Button("Play the computer") {
        change { game in
          if !game.hasSoloSave, let snapshot = try soloSave.read() {
            try game.restore(snapshot, save: soloSave)
          }
          if !game.hasSoloSave || game.need?.kind == "over" { prepareSetup(game) }
        }
      }
      if let solo {
        if solo.hasSoloSave {
          Button("Score sheet", action: showSheet)
          if solo.need?.kind != "over" {
            Button(solo.need?.resignPending == nil ? "Resign…" : "Resigning…") { suspendThrow(); confirmingResignation = true }
              .disabled(solo.need?.resignPending != nil)
          }
        }
        Text(solo.versionLabel.text)
      }
    }
  }

  private var lineButton: some View {
    Button(immersive ? "Return to tabletop" : "Throwing line", action: switchPresentation)
      .disabled(match.switching)
  }

  private func leaveReplay() {
    guard !match.switching else { return }
    let returnToTabletop = match.replayFromTabletop
    match.replay = nil
    do { try match.refresh() } catch { message = error.localizedDescription }
    if returnToTabletop { switchPresentation() }
  }

  private func switchPresentation() {
    guard !match.switching else { return }
    match.switching = true
    suspendThrow()
    Task {
      defer { match.switching = false }
      if immersive {
        openWindow(id: "park")
        match.atLine = false
        await dismissSpace()
      } else if await openSpace(id: "tracked-throw") == .opened {
        match.atLine = true
        dismissWindow(id: "park")
      } else {
        match.replay = nil
      }
    }
  }

  private func suspendThrow() {
    match.cancel()
    pull = nil
  }

  private func showSheet() {
    suspendThrow()
    change { sheet = try $0.sheet() }
  }

  private func prepareSetup(_ game: PitchSession) {
    suspendThrow()
    selections = game.options.load(.standard)
    setup = true
  }

  private func receiveLink(_ url: URL) {
    guard let link = PitchLink(url.absoluteString) else { return }
    guard let solo else { pendingLink = link; return }
    if let game = online.connection, game.link == link,
       [.connecting, .reconnecting, .lobby, .match].contains(game.stage) { return }
    match.replay = nil
    suspendThrow()
    change { try $0.cancelInput(); try $0.finishFlight() }
    setup = false
    choosingPractice = false
    confirmingResignation = false
    sheet = nil
    online.enter(link, create: false, solo: solo)
  }

  private func attachBoard() throws {
    suspendThrow()
    guard let game = pitch else { return }
    game.onFeedback = { [weak game, weak match] cue in
      guard let game, let match else { return }
      (match.atLine ? match.lineBoard : match.tabletop)?.feedback(cue, scene: game.scene)
    }
    online.connection?.changed = { [weak match] in try? match?.refresh() }
    try match.refresh()
  }

  private var soloSave: MatchSave {
    var directory = URL.applicationSupportDirectory
    #if DEBUG && targetEnvironment(simulator)
    if let value = ProcessInfo.processInfo.environment["VISION_TEST_SAVE"], let id = UUID(uuidString: value) {
      directory = URL.temporaryDirectory.appending(path: id.uuidString, directoryHint: .isDirectory)
    }
    #endif
    return MatchSave(file: directory.appending(path: "solo-match.json"))
  }

  private enum Position: String, CaseIterable {
    case inkast = "Drill the group", raise = "Choose a raise", throwLine = "Throw at the group"
    var resource: String {
      switch self { case .inkast: "ParkInkast"; case .raise: "ParkRaise"; case .throwLine: "ParkSnapshot" }
    }
  }

  private func bundled(_ name: String) throws -> String {
    guard let url = Bundle.main.url(forResource: name, withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
    return try String(contentsOf: url, encoding: .utf8)
  }

  private func load(_ position: Position, on game: PitchSession) throws {
    suspendThrow()
    try game.restore(try bundled(position.resource), save: nil)
    game.dismissHandoff()
    choosingStance = false
    pull = nil
  }

  private func change(_ action: (PitchSession) throws -> Void) {
    guard let pitch else { return }
    do {
      try action(pitch)
      try match.refresh()
    } catch { message = String(describing: error) }
  }

}
