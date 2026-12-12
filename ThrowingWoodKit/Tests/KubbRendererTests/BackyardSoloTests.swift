import Foundation
import KubbPitch
import Testing

@testable import KubbRenderer

/// The Backyard's lineup on the engine (3.0 polish; the web's `matchTeams`): 1 v 1 is the
/// match against the computer as it always was, bigger sides seat each bot as a computer
/// player on its team.
@Suite(.serialized) @MainActor struct BackyardSoloTests {
  private func teams(_ app: PitchSession) throws -> JSONNode {
    let snap = try JSONNode.parse(try app.engine.call("snapshot"))
    return try #require(snap["opts"]?["teams"] ?? snap["teams"])
  }

  @Test func oneOnOneIsTheComputerAsBefore() throws {
    let app = try PitchSession(appVersion: "test")
    try app.startSolo(
      name: "Mighty Maple", selections: [:], save: nil, lineup: Backyard(sides: 1, a: [], b: ["pro"]), seed: 7)
    let t = try teams(app)
    #expect(t["B"]?["name"]?.string == "Computer")
    #expect(t["B"]?["players"]?.items[0]["name"]?.string == "Computer")
    #expect(app.need != nil)
  }

  @Test func twoAsideSeatsTheBots() throws {
    let app = try PitchSession(appVersion: "test")
    try app.startSolo(
      name: "Mighty Maple", selections: [:], throw: "hard", save: nil,
      lineup: Backyard(sides: 2, a: ["club"], b: ["pro", "beginner"]), seed: 7)
    let t = try teams(app)
    #expect(t["A"]?["players"]?.items[0]["name"]?.string == "Mighty Maple")
    #expect(t["A"]?["players"]?.items[1]["name"]?.string == "Club Bot")
    #expect(t["A"]?["players"]?.items[1]["cpu"]?.bool == true)
    #expect(t["B"]?["players"]?.items[0]["level"]?.string == "pro")
    #expect(t["B"]?["players"]?.items[1]["name"]?.string == "Beginner Bot")
    #expect(t["B"]?["name"]?.string != "Computer")
    #expect(app.need != nil && app.need?.kind != "over")
  }
}
