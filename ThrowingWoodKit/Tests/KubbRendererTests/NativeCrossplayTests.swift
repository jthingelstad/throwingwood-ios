#if os(visionOS)
import CoreGraphics
import Foundation
import KubbPitch
import Testing
import KubbRenderer

/// Sends a measured spatial stroke to a Chromium host over a real local Worker. The
/// browser reports its own WASM engine hash once the received action has committed.
@MainActor struct NativeCrossplayTests {
  private nonisolated static let peerPort = ProcessInfo.processInfo.environment["VISION_BROWSER_PEER"].flatMap(UInt16.init)

  private struct Peer: Decodable {
    let code: String, hash: String
    let port: UInt16, apiPort: UInt16, seq: Int
  }

  @Test(.enabled(if: peerPort != nil))
  func spatialThrowReachesBrowserAfterReconnect() async throws {
    let port = try #require(Self.peerPort)
    let url = try #require(URL(string: "http://127.0.0.1:\(port)/state"))
    func read() async throws -> Peer {
      let (data, _) = try await URLSession.shared.data(from: url)
      return try JSONDecoder().decode(Peer.self, from: data)
    }

    let peer = try await read()
    let server = try #require(URL(string: "ws://127.0.0.1:\(peer.port)"))
    let api = try #require(URL(string: "http://127.0.0.1:\(peer.apiPort)/api"))
    let link = try #require(PitchLink(peer.code))
    let game = try OnlinePitch(url: server, link: link, create: false, name: "Brave Birch", appVersion: "0.0-test",
                               api: PitchAPI(base: api, appVersion: "0.0-test"))
    defer { game.close() }
    game.connect()
    try await game.pitch.ready()
    try await game.team("A")
    let clock = ContinuousClock()
    let deadline = clock.now + .seconds(30)
    while clock.now < deadline {
      try game.tick(1.0 / 60)
      game.board.dismissHandoff()
      if game.stage == .match && game.controller.mayAct && game.board.canAim { break }
      try await Task.sleep(for: .milliseconds(12))
    }
    try #require(game.stage == .match && game.board.need?.kind == "throw" && game.board.canAim)
    let contact = try #require(game.board.beginMeterInput())
    try game.applyStroke(.down, offset: .zero, time: 0, contact: contact)
    try game.applyStroke(.move, offset: .init(x: 0, y: 0.22), time: 0.3, contact: contact)
    let moved = try game.applyStroke(.move, offset: .init(x: 0, y: -0.08), time: 0.37, contact: contact)
    let lifted = try game.applyStroke(.up, offset: .init(x: 0, y: -0.09), time: 0.38, contact: contact)
    try #require(moved || lifted)
    game.background()
    game.connect()

    var browser = peer
    let settled = clock.now + .seconds(30)
    while clock.now < settled {
      try game.tick(0.016)
      browser = try await read()
      if browser.seq == 1 && game.displayedSeqForProbe == 1 && game.controller.outstanding.isEmpty { break }
      try await Task.sleep(for: .milliseconds(50))
    }
    #expect(browser.seq == 1 && game.displayedSeqForProbe == 1)
    #expect(!browser.hash.isEmpty && game.displayedHash == browser.hash)
    #expect(game.controller.outstanding.isEmpty)
  }
}
#endif
