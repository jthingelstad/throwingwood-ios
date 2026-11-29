import Foundation
import Testing

@testable import KubbEngine

struct GroundCacheTests {
  private struct View: Decodable { let groundRevision: Int? }

  @Test func cachedGroundFollowsTheCommittedPitch() throws {
    let engine = try Engine(appVersion: "test")
    func revision() throws -> Int? {
      try JSONDecoder().decode(View.self, from: Data(engine.call("view").utf8)).groundRevision
    }
    _ = try engine.call("new", json: #"{"mode":"match","scene":"day","cpu":"both","seed":77,"first":"A","maxTurns":2}"#)
    let initial = try engine.call("snapshot")
    let initialRevision = try revision()
    guard engine.features.contains("ground") else {
      #expect(try engine.pitchGround(revision: initialRevision) == nil)
      return
    }
    let fresh = try #require(try engine.pitchGround(revision: initialRevision))
    #expect(try engine.pitchGround(revision: initialRevision) === fresh)
    _ = try engine.call("cpuPlay", json: #"{"recordings":false}"#)
    let changed = try #require(try revision())
    let worn = try #require(try engine.pitchGround(revision: changed))
    #expect(worn !== fresh)
    #expect(worn.detail?.isEmpty == false)
    #expect(try engine.pitchGround(revision: changed) === worn)
    let saved = try engine.call("snapshot")
    _ = try engine.call("restore", json: saved)
    let restored = try #require(try engine.pitchGround(revision: try revision()))
    #expect(restored !== worn)
    #expect(restored.detail?.first?.h == worn.detail?.first?.h)
    _ = try engine.call("restore", json: initial)
    #expect(try revision() == initialRevision)
    #expect(try engine.pitchGround(revision: initialRevision)?.detail?.isEmpty != false)
  }
}
