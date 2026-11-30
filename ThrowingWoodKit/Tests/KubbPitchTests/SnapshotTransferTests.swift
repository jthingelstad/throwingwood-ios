import Foundation
import KubbEngine
import Testing

@testable import KubbPitch

@MainActor struct SnapshotTransferTests {
  /// Seed 77, a seeded computer match. Action 799 takes the canonical head over
  /// the Worker’s 64 KiB limit. Play just the crossing from its actual checkpoint.
  @Test func oversizedBeachHeadKeepsTheCanonicalState() throws {
    let url = try #require(Bundle.module.url(forResource: "Fixtures/beach-limit", withExtension: "json"))
    let fixture = try JSONNode.parse(String(contentsOf: url, encoding: .utf8))
    let before = try #require(fixture["before"]?.string)
    let action = try #require(fixture["action"])
    let hash = try #require(fixture["hash"]?.string)
    let author = try Engine(appVersion: "0.0-test")
    let limit = 65_536
    #expect(before.utf8.count <= limit)
    #expect(PitchController.transferHead(before, on: author, limit: limit) == before)

    _ = try author.call("restore", json: before)
    let applied = try JSONNode.parse(author.call("apply", json: action.raw.text))
    try #require(applied["ok"]?.bool == true)
    let canonical = try author.call("snapshot")
    #expect(canonical.utf8.count > limit)
    #expect(try author.hash() == hash)

    let transfer = PitchController.transferHead(canonical, on: author, limit: limit)
    #expect(transfer.utf8.count <= limit)
    #expect(transfer != canonical)
    #expect(try author.call("snapshot") == canonical)

    let joiner = try Engine(appVersion: "0.0-test")
    #expect(Names(engine: joiner).check(snap: transfer).allowed)
    _ = try joiner.call("restore", json: Names.checkedRestore(transfer, strict: true))
    #expect(try joiner.hash() == hash)
    #expect(try joiner.call("snapshot") == canonical)
  }
}
