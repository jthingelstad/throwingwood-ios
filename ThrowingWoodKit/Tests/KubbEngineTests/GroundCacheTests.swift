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
    #expect(engine.features.contains("ground"))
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

  @Test func beachDeltasMatchFullExportsAcrossLandingsAndRestore() throws {
    let engine = try Engine(appVersion: "test")
    #expect(engine.features.contains("groundDelta"))
    let decoder = JSONDecoder()
    func read() throws -> PitchGround {
      let view = try decoder.decode(View.self, from: Data(engine.call("view").utf8))
      return try #require(try engine.pitchGround(revision: view.groundRevision))
    }
    func check(_ actual: PitchGround) throws {
      let reply = try decoder.decode(GroundReply.self, from: Data(engine.call("ground").utf8))
      let full = try #require(reply.pitch)
      #expect(actual.scene == full.scene)
      #expect(actual.flat == full.flat)
      #expect(actual.x0 == full.x0 && actual.y0 == full.y0 && actual.step == full.step)
      #expect(actual.nx == full.nx && actual.ny == full.ny)
      #expect(actual.top == full.top && actual.bottom == full.bottom)
      #expect(actual.h == full.h && actual.slopeX == full.slopeX && actual.slopeY == full.slopeY)
      #expect(actual.hard == full.hard && actual.thick == full.thick)
      #expect(actual.detail?.count == full.detail?.count)
      for (a, b) in zip(actual.detail ?? [], full.detail ?? []) {
        #expect(a.x0 == b.x0 && a.y0 == b.y0 && a.step == b.step)
        #expect(a.nx == b.nx && a.ny == b.ny)
        #expect(a.h == b.h && a.slopeX == b.slopeX && a.slopeY == b.slopeY)
      }
    }

    _ = try engine.call("new", json: #"{"mode":"match","scene":"beach","cpu":"A","seed":31,"first":"A","opening":"six"}"#)
    let start = try engine.call("snapshot")
    let fresh = try read()
    try check(fresh)

    // Generate an actual computer turn, then replay its throws one by one.
    let played = try engine.call("cpuPlay", json: #"{"recordings":false}"#)
    let expected = try engine.hash()
    let output = try #require(JSONSerialization.jsonObject(with: Data(played.utf8)) as? [String: Any])
    let steps = try #require(output["steps"] as? [[String: Any]])
    #expect(steps.count >= 2)
    _ = try engine.call("restore", json: start)
    var previous = try read()
    var refreshes = 0
    for step in steps {
      let action = try #require(step["a"])
      let text = String(decoding: try JSONSerialization.data(withJSONObject: action), as: UTF8.self)
      _ = try engine.call("apply", json: text)
      let next = try read()
      if previous !== next { refreshes += 1 }
      try check(next)
      previous = next
    }
    #expect(refreshes >= 2)
    #expect(try engine.hash() == expected)
    let saved = try engine.call("snapshot")
    _ = try engine.call("restore", json: saved)
    let restored = try read()
    #expect(restored !== previous)
    try check(restored)
    _ = try engine.call("restore", json: start)
    try check(read())
  }
}
