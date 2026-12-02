import Foundation
import Testing

@testable import KubbEngine

/// From engine 1.10.0 the pitch does not change during a match (kubb-engine
/// docs/CLIENTS.md "1.10.0"): the app fetches `ground` once a match and draws it until
/// the next match, practice, restore or replay.
struct GroundCacheTests {
  @Test func theGroundIsFetchedOnceAMatch() throws {
    let engine = try Engine(appVersion: "test")
    #expect(engine.features.contains("ground"))
    #expect(!engine.features.contains("groundDelta"))
    _ = try engine.call("new", json: #"{"mode":"match","scene":"beach","cpu":"both","seed":77,"first":"A","maxTurns":2}"#)
    let fresh = try #require(try engine.pitchGround())
    #expect(try engine.pitchGround() === fresh)
    let view = try #require(try JSONSerialization.jsonObject(with: Data(engine.call("view").utf8)) as? [String: Any])
    #expect(view["groundRevision"] == nil)
    _ = try engine.call("cpuPlay", json: #"{"recordings":false}"#)
    // the same pitch after a turn of landings: nothing to fetch again
    #expect(try engine.pitchGround() === fresh)
    let reply = try JSONDecoder().decode(GroundReply.self, from: Data(engine.call("ground").utf8))
    let after = try #require(reply.pitch)
    #expect(after.h == fresh.h && after.hard == fresh.hard && after.thick == fresh.thick)
    // Beach is loose sand, the same everywhere
    #expect(after.hard.allSatisfy { $0 == 0 } && after.thick.allSatisfy { $0 == 0 })
    // a restore installs a match: fetched again, and the same pitch
    _ = try engine.call("restore", json: try engine.call("snapshot"))
    let restored = try #require(try engine.pitchGround())
    #expect(restored !== fresh)
    #expect(restored.h == fresh.h)
  }

  @Test func theFlatScenesAreFlat() throws {
    let engine = try Engine(appVersion: "test")
    for scene in ["court", "neon", "tournament"] {
      _ = try engine.call("new", json: #"{"mode":"match","scene":"\#(scene)","cpu":"both","seed":5,"first":"A"}"#)
      let g = try #require(try engine.pitchGround(), "\(scene)")
      #expect(g.flat, "\(scene)")
      #expect(g.height(x: 1.2, y: 3.4) == 0, "\(scene)")
    }
  }
}
