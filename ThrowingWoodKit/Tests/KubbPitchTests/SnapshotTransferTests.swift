import Foundation
import KubbEngine
import Testing

@testable import KubbPitch

@MainActor struct SnapshotTransferTests {
  /// A head over the pitch's limit goes as the engine's wire form (`snapshotTransfer`) when
  /// that is smaller, and a joiner restores it to the same canonical state. Engine 1.10's snapshots carry no
  /// ground (no `wear`) and stay well under the 64 KiB limit, so the limit is set just under
  /// a seeded Beach match's head here.
  @Test func anOversizedHeadKeepsTheCanonicalState() throws {
    let author = try Engine(appVersion: "0.0-test")
    _ = try author.call("new", json: #"{"mode":"match","scene":"beach","seed":77,"first":"A","cpu":"both","togo":false}"#)
    for _ in 0..<3 { _ = try author.call("cpuPlay", json: #"{"recordings":false}"#) }
    let canonical = try author.call("snapshot")
    let hash = try author.hash()
    #expect(canonical.utf8.count < 65_536)
    #expect(PitchController.transferHead(canonical, on: author, limit: 65_536) == canonical)
    // over the limit: the wire form where the engine's packing makes it smaller, else the
    // snapshot itself (a 1.10 head has little to pack); either restores the same match
    let limit = canonical.utf8.count - 1
    let transfer = PitchController.transferHead(canonical, on: author, limit: limit)
    #expect(transfer == canonical || transfer.utf8.count < canonical.utf8.count)
    #expect(try author.call("snapshot") == canonical)

    let joiner = try Engine(appVersion: "0.0-test")
    #expect(Names(engine: joiner).check(snap: transfer).allowed)
    _ = try joiner.call("restore", json: Names.checkedRestore(transfer, strict: true))
    #expect(try joiner.hash() == hash)
    #expect(try joiner.call("snapshot") == canonical)
  }
}
