import CoreGraphics
import Foundation
import KubbEngine
import KubbPitch
import Testing

@testable import KubbRenderer

/// The same settled sand must appear on the next aim, after a cold start and on a rejoined pitch.
@MainActor struct BeachMatchTests {
  private let setup = #"{"mode":"match","scene":"beach","seed":77,"first":"A","opening":"six","togo":false,"cpu":"B","wind":"off"}"#
  private let dt = 1.0 / 60

  private func throwBaton(_ board: PitchSession) throws {
    board.dismissHandoff()
    try #require(board.canAim)
    for point in try SliceTests.armPoints(board.dial) {
      board.sample(point)
      try board.tick(dt)
    }
    board.sample(nil)
    try board.tick(dt)
    try #require(board.playing)
  }

  private func finish(_ board: PitchSession, keeping ground: PitchGround? = nil) throws {
    var heldReleaseGround = true
    for _ in 0..<4000 {
      guard board.playing else { break }
      if let ground { heldReleaseGround = heldReleaseGround && board.scene.terrain === ground }
      try board.tick(dt)
    }
    #expect(heldReleaseGround)
    try #require(!board.playing)
  }

  @Test func anOrdinaryBeachThrowKeepsItsNewGroundInTheSaveAndOnReconnect() throws {
    let dir = URL.temporaryDirectory.appending(path: "beach-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let save = MatchSave(file: dir.appending(path: "solo-match.json"))
    let board = try PitchSession(appVersion: "test")
    try board.openMatch("new", json: setup, save: save)
    try board.checkpoint()
    try #require(board.scene.look == "beach")
    let releaseGround = try #require(board.scene.terrain)
    let releasePatches = try #require(releaseGround.detail?.count)
    try throwBaton(board)
    try finish(board, keeping: releaseGround)

    let settled = try #require(board.scene.terrain)
    let replacedGround = settled !== releaseGround
    #expect(replacedGround)
    let settledPatchCount = settled.detail?.count ?? 0
    try #require(settledPatchCount > releasePatches)
    let patch = try #require(settled.detail?.last)
    let points = (0..<patch.ny).flatMap { row in
      (0..<patch.nx).map { col in
        (patch.x0 + Double(col) * patch.step, patch.y0 + Double(row) * patch.step)
      }
    }
    let heights = points.map { settled.height(x: $0.0, y: $0.1) }
    #expect(zip(points, heights).contains { point, height in
      abs(releaseGround.height(x: point.0, y: point.1) - height) > 0.001
    })
    let snapshot = try #require(try save.read())
    let hash = try board.engine.hash()
    let resumed = try PitchSession(appVersion: "test")
    try resumed.restore(snapshot, save: save)
    #expect(try resumed.engine.hash() == hash)
    #expect(resumed.trailComplete)
    let resumedGround = try #require(resumed.scene.terrain)
    #expect(points.map { resumedGround.height(x: $0.0, y: $0.1) } == heights)

    let kept = try #require(save.readTrail()).trail
    let replay = try Engine(appVersion: "test")
    let replayJSON = JS.object([
      ("start", .string(kept.start)),
      ("log", .array(kept.entries.map { .object([("a", .raw($0.action)), ("h", .string($0.hash))]) })),
    ])
    _ = try replay.call("replayLoad", json: replayJSON.ascii)
    for _ in kept.entries {
      let result = try JSONNode.parse(replay.call("replayStep"))
      try #require(result["ok"]?.bool == true)
    }
    #expect(try replay.hash() == hash)
    let replayedGround = try #require(try replay.pitchGround())
    #expect(points.map { replayedGround.height(x: $0.0, y: $0.1) } == heights)

    let fake = FakePitch()
    let online = try OnlinePitch(
      url: URL(string: "ws://127.0.0.1:1")!, link: try #require(PitchLink(fake.code)), create: false,
      name: "Brave Birch", appVersion: "test",
      defaults: UserDefaults(suiteName: "beach-\(UUID().uuidString)")!, factory: fake.factory)
    defer { online.close() }
    let match = JS.object([
      ("n", .int(1)), ("seq", .int(1)), ("hash", .string(hash)),
      ("engine", .string(board.engine.engineVersion)), ("snap", .string(snapshot)),
    ])
    try online.present(.restore(JSONNode.parse(match.json)))
    let rejoinedGround = try #require(online.board.scene.terrain)
    #expect(try online.board.engine.hash() == hash)
    #expect(points.map { rejoinedGround.height(x: $0.0, y: $0.1) } == heights)
  }

  /// Opt-in frame-cost measurement for a worn Beach match. Run by itself in an optimized build.
  @Test func beachFrameTiming() throws {
    guard ProcessInfo.processInfo.environment["BEACH_FRAME_TIMING"] == "1" else { return }
    let size = CGSize(width: 390, height: 844)
    let context = try #require(CGContext(
      data: nil, width: 1170, height: 2532, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.scaleBy(x: 3, y: 3)
    for minor in Engine.carried where minor == Engine.newest || minor == "1.8" {
      let board = try PitchSession(appVersion: "test")
      try board.useEngine(minor: minor)
      try board.openMatch("new", json: setup, save: nil)
      var phase = [String: [Double]]()
      for _ in 0..<6 {
        try throwBaton(board)
        for _ in 0..<4000 {
          guard board.playing else { break }
          let began = DispatchTime.now().uptimeNanoseconds
          let computing = board.inFlight
          try board.tick(dt)
          let updated = DispatchTime.now().uptimeNanoseconds
          let label: String
          if !board.playing { label = "settled" }
          else { label = computing ? "compute" : "playback" }
          PitchRenderer.draw(in: context, size: size, camera: board.camera, scene: board.scene,
                             effects: board.effects, time: board.lookTime)
          context.flush()
          let painted = DispatchTime.now().uptimeNanoseconds
          phase[label + " update", default: []].append(Double(updated - began) / 1e6)
          phase[label + " draw", default: []].append(Double(painted - updated) / 1e6)
          phase[label, default: []].append(Double(painted - began) / 1e6)
        }
        try #require(!board.playing)
      }
      for (label, frames) in phase.sorted(by: { $0.key < $1.key }) {
        let samples = frames.sorted()
        let costs = [0.5, 0.95, 0.99, 1].map {
          String(format: "%.2f", samples[Int(Double(samples.count - 1) * $0)])
        }
        print("Beach \(minor) 3x \(label) \(samples.count) frames p50/p95/p99/max ms \(costs.joined(separator: "/"))")
      }
    }
  }

  @Test func aKeptBeachMatchUsesItsOriginalFootprintOnlyGround() throws {
    let old = try Engine(minor: "1.8", appVersion: "test")
    _ = try old.call("new", json: setup)
    let board = try PitchSession(appVersion: "test")
    try board.restore(old.call("snapshot"), save: nil)
    let ground = try #require(board.scene.terrain)
    #expect(board.engine.minor == "1.8")
    #expect(ground.detail?.count == 6)
    try throwBaton(board)
    try finish(board)
    #expect(board.scene.terrain?.detail?.count == 6)
  }
}
