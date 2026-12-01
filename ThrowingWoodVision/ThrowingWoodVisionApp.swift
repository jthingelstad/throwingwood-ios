import KubbRenderer
import RealityKit
import SwiftUI

@main
struct ThrowingWoodVisionApp: App {
  @State private var tracked = TrackedThrow()
  var body: some SwiftUI.Scene {
    Window("Throwing Wood", id: "park") { ParkView(tracked: tracked) }
      .windowStyle(.volumetric)
      .defaultSize(width: 0.85, height: 0.55, depth: 0.92, in: .meters)
    ImmersiveSpace(id: "tracked-throw") {
      ThrowingLine(tracked: tracked)
    }
    .immersionStyle(selection: .constant(.mixed), in: .mixed)
  }
}

private struct ParkView: View {
  let tracked: TrackedThrow
  @Environment(\.openImmersiveSpace) private var openSpace
  @Environment(\.dismissImmersiveSpace) private var dismissSpace
  @State private var trackingRequested = false
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var pitch: PitchSession?
  @State private var board = SpatialPitch()
  @State private var message: String?
  @State private var choosingStance = false
  @State private var playingSavedMatch = false
  @State private var revision = 0
  @State private var activeStroke: Stroke?

  private struct Stroke {
    let id: UInt64
    let start: TimeInterval
  }

  var body: some View {
    RealityView { content in
      content.add(board.root)
      board.root.scale = .init(repeating: 0.102)
      board.root.orientation = .init(angle: 0.48, axis: [1, 0, 0])
    }
    .gesture(SpatialTapGesture().targetedToAnyEntity().onEnded { tap in
      let point = tap.convert(tap.location3D, from: .local, to: board.root)
      change { try $0.spatialTarget(point, stance: choosingStance) }
    })
    .ornament(attachmentAnchor: .scene(.bottomFront), contentAlignment: .top) {
      controls.padding(18).glassBackgroundEffect()
    }
    .onDisappear {
      tracked.cancel()
      tracked.updateBoard = nil
      if trackingRequested { Task { await dismissSpace() } }
    }
    .onChange(of: tracked.isOpen) { wasOpen, isOpen in
      if wasOpen && !isOpen { trackingRequested = false }
    }
    .task(id: phase) {
      guard phase == .active else {
        activeStroke = nil
        tracked.cancel()
        change { try $0.cancelInput(); try $0.finishFlight() }
        return
      }
      do {
        if pitch == nil {
          let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
          let game = try PitchSession(appVersion: version)
          if let snapshot = try soloSave.read() {
            try game.restore(snapshot, save: soloSave)
            playingSavedMatch = true
          } else {
            try load(.throwLine, on: game)
          }
          try await board.prepareSound()
          game.onFeedback = { [weak game, board] cue in
            if let scene = game?.scene { board.feedback(cue, scene: scene) }
          }
          tracked.pitch = game
          tracked.updateBoard = { [weak game, board] in
            if let scene = game?.scene {
              try board.update(scene)
              try tracked.lineBoard?.update(scene)
              revision &+= 1
            }
          }
          pitch = game
          try board.update(game.scene)
        }
        guard let pitch else { return }
        let clock = ContinuousClock()
        var last = clock.now
        while !Task.isCancelled {
          let now = clock.now
          let elapsed = (now - last).components
          last = now
          pitch.reduceMotion = reduceMotion
          if try pitch.tick(Double(elapsed.seconds) + Double(elapsed.attoseconds) * 1e-18) {
            try board.update(pitch.scene)
            try tracked.lineBoard?.update(pitch.scene)
            revision &+= 1
          }
          try await Task.sleep(for: .milliseconds(16))
        }
      } catch is CancellationError {
      } catch { message = String(describing: error) }
    }
  }

  @ViewBuilder private var controls: some View {
    let _ = revision
    VStack(spacing: 10) {
      if let message {
        Text(message)
        Button("Return to practice") { self.message = nil; change { try $0.practice(scene: "day") } }
      } else if let pitch {
        HStack {
          Text("Park").font(.headline)
          Text(pitch.need?.winner.map { "\($0.winnerName) wins" } ?? pitch.result?.headline ?? pitch.railAt ?? "Practice")
          Menu("Play") {
            ForEach(Position.allCases, id: \.self) { position in
              Button(position.rawValue) { change { try load(position, on: $0) } }
            }
            Button("Watch the shot") {
              change {
                try load(.throwLine, on: $0)
                try $0.showRecordedThrow(try bundled("ParkAction"))
              }
            }
            Button("Practice") {
              change { try $0.practice(scene: "day"); playingSavedMatch = false }
            }
            Button("Play the computer") {
              change { game in
                if let snapshot = try soloSave.read(), !(playingSavedMatch && game.need?.kind == "over") {
                  try game.restore(snapshot, save: soloSave)
                } else {
                  try game.startSolo(name: "", selections: ["scene": "day"], save: soloSave)
                }
                playingSavedMatch = true
              }
            }
          }
          Button(trackingRequested ? "Tabletop" : "Throwing line") {
            Task {
              if trackingRequested {
                await dismissSpace()
                trackingRequested = false
              } else {
                trackingRequested = true
                if await openSpace(id: "tracked-throw") != .opened { trackingRequested = false }
              }
            }
          }
        }
        if trackingRequested {
          HStack {
            if tracked.wantsHands {
              Text(tracked.prompt)
            } else if tracked.isOpen {
              Button("Try tracked throw") { tracked.wantsHands = true }
            }
            if tracked.available && pitch.canAim && !tracked.armed {
              Button("Arm throw") { tracked.arm() }
            }
            if tracked.wantsHands {
              Button("Use compact throw") { tracked.cancel(); tracked.wantsHands = false }
            }
          }
        }
        if let handoff = pitch.handoff {
          Button("Start \(handoff.toName)’s turn") { change { $0.dismissHandoff() } }
        } else if pitch.canAim {
          HStack {
            Picker("Tap pitch to", selection: $choosingStance) {
              Text("Aim").tag(false)
              Text("Stand").tag(true)
            }.pickerStyle(.segmented).frame(width: 174)
            Text("Pull down, flick up, release")
              .frame(width: 240, height: 64)
              .overlay(alignment: .bottom) { SwingGauge(dial: pitch.dial).padding(.horizontal, 26).padding(.bottom, 8) }
              .background(.thinMaterial, in: .capsule)
              .gesture(DragGesture(minimumDistance: 0).onChanged { move($0, ended: false) }
                .onEnded { move($0, ended: true) })
          }
        } else if pitch.need?.kind == "raise", pitch.need?.cpu != true {
          HStack {
            ForEach(pitch.need?.ends ?? [], id: \.which) { end in
              Button("Raise end \(end.which)") { change { _ = try $0.raise(end: end.which) } }
                .tint(end.which == 1 ? .blue : .orange)
                .disabled(end.ok == false)
            }
          }
        } else if pitch.need?.kind == "punish", pitch.need?.cpu != true {
          Text("Tap the pitch to place the kubb.")
          Button("Place kubb") { change { try $0.placePunishment() } }.disabled(pitch.placement?.ok != true)
        }
      } else { ProgressView("Opening Park") }
    }
  }

  private var soloSave: MatchSave {
    MatchSave(file: URL.applicationSupportDirectory.appending(path: "solo-match.json"))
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
    tracked.cancel()
    try game.restore(try bundled(position.resource), save: nil)
    game.dismissHandoff()
    playingSavedMatch = false
    choosingStance = false
    activeStroke = nil
  }

  private func change(_ action: (PitchSession) throws -> Void) {
    guard let pitch else { return }
    do {
      try action(pitch)
      try board.update(pitch.scene)
      try tracked.lineBoard?.update(pitch.scene)
      revision &+= 1
    } catch { message = String(describing: error) }
  }

  private func move(_ drag: DragGesture.Value, ended: Bool) {
    change { pitch in
      let time = drag.time.timeIntervalSinceReferenceDate
      if activeStroke == nil {
        guard !ended, let id = pitch.beginMeterInput() else { return }
        activeStroke = Stroke(id: id, start: time)
        try pitch.applyStroke(.down, offset: .zero, time: 0, contact: id)
      }
      guard let stroke = activeStroke else { return }
      let offset = CGPoint(x: drag.translation.width / 240, y: drag.translation.height / 240)
      try pitch.applyStroke(ended ? .up : .move, offset: offset, time: time - stroke.start, contact: stroke.id)
      if ended { activeStroke = nil }
    }
  }
}
