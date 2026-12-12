import Foundation
import Testing

@testable import KubbPitch

/// A pitch's games (2.1.2, No Games setting): read, grouped into evenings, tonight's
/// score and streaks as the web's src/replay/games.js does them.
@Suite struct PitchGamesTests {
  static let hour = PitchGames.eveningGap
  static func line(_ n: Int, _ v: Int?, _ w: String?) -> GameLine {
    GameLine(n: n, v: v, winner: w, turn: nil, a: "Team A", b: "Team B")
  }

  @Test func theAnswersLinesAreChecked() throws {
    let reply = try JSONNode.parse(#"""
      {"pitch":"k7mpq2rstwxy","v":3,"games":[
        {"n":2,"v":1700000000000,"winner":"B","turn":18,"names":{"A":"Brave Birch","B":"Computer"}},
        {"n":1,"v":1699999000000,"winner":"A","names":{"A":"<b>","B":"Salty Moss"}},
        {"n":2,"winner":"A"},
        {"n":0},{"n":1.5},{"n":10000},"x",
        {"n":3,"v":-4,"winner":"C","turn":0}
      ]}
      """#)
    let lines = PitchGames.lines(reply) { $0.range(of: "^[A-Za-z ]+$", options: .regularExpression) != nil }
    #expect(lines.map(\.n) == [1, 2, 3])
    #expect(lines[0].a == "Team A" && lines[0].b == "Salty Moss", "a name that does not pass is the side's")
    #expect(lines[1].winner == "B" && lines[1].turn == 18 && lines[1].v == 1_700_000_000_000)
    #expect(lines[2].v == nil && lines[2].winner == nil && lines[2].turn == nil)
    #expect(PitchGames.lines(try JSONNode.parse(#"{"games":7}"#)).isEmpty)
  }

  @Test func anEveningEndsAfterAnHourWithNoGame() {
    let t = 1_700_000_000_000
    let lines = [
      Self.line(1, t, "A"), Self.line(2, t + Self.hour, "A"),  // the hour's edge: same evening
      Self.line(3, t + 2 * Self.hour + 1, "B"),  // more than an hour: a new one
      Self.line(4, nil, nil),
    ]
    let e = PitchGames.evenings(lines)
    #expect(e.count == 2)
    #expect(e[0].lines.map(\.n) == [4, 3] && e[0].a == 0 && e[0].b == 1 && e[0].end == t + 2 * Self.hour + 1)
    #expect(e[1].lines.map(\.n) == [2, 1] && e[1].a == 2)
  }

  @Test func tonightIsTheLastEveningWhileItsLastGameIsUnderAnHourOld() throws {
    let t = 1_700_000_000_000
    let lines = [Self.line(1, t, "A"), Self.line(2, t + 1000, "B"), Self.line(3, t + 2000, nil)]
    let tonight = try #require(PitchGames.tonight(lines, now: t + 2000 + Self.hour))
    #expect(tonight.a == 1 && tonight.b == 1, "an unverified game counts for nobody")
    #expect(PitchGames.tonightWords(tonight) == "Tonight: Team A 1 · Team B 1")
    #expect(PitchGames.tonight(lines, now: t + 2001 + Self.hour) == nil)
    #expect(PitchGames.tonight([], now: t) == nil)
  }

  @Test func aStreakMarksTheGameThatEndsARunOfThree() {
    let t = 1_700_000_000_000
    let w = ["A", "A", "A", "B", "B", "B", "B", "A", "A"]
    var lines = w.enumerated().map { Self.line($0.offset + 1, t + $0.offset * 1000, $0.element) }
    #expect(PitchGames.streaks(lines) == [3: 3, 7: 4])
    // a run does not cross evenings
    lines = [Self.line(1, t, "A"), Self.line(2, t + 1, "A"), Self.line(3, t + 2 * Self.hour, "A")]
    #expect(PitchGames.streaks(lines).isEmpty)
  }

  @Test func theWords() {
    let t = 1_700_000_000_000
    let e = PitchGames.evenings([Self.line(1, t, "A")])[0]
    #expect(PitchGames.eveningTitle(e, now: t + 10) == "TONIGHT · TEAM A 1 · TEAM B 0")
    let old = PitchGames.eveningTitle(e, now: t + 2 * Self.hour)
    #expect(old.hasSuffix(" · TEAM A 1 · TEAM B 0") && old.contains("NOV"), "\(old)")
    let g = GameLine(n: 5, v: t, winner: nil, turn: 1, a: "Brave Birch", b: "Computer")
    #expect(PitchGames.won(g) == "Over")
    #expect(PitchGames.won(Self.line(1, t, "B")) == "Team B won")
    #expect(PitchGames.who(g) { $0 == "Computer" ? "Club Bot" : $0 } == "Brave Birch v Club Bot · 1 turn")
    #expect(PitchGames.title("Quiet Fjord") == "Quiet Fjord's games")
    #expect(PitchGames.title(nil) == "This pitch's games")
    #expect(PitchGames.head(scene: "Snow", quick: false, fadesAt: t).hasPrefix("Snow · open until "))
    #expect(PitchGames.head(scene: "Snow", quick: true, fadesAt: nil) == "Snow · today only")
    #expect(PitchGames.head(scene: "Snow", quick: false, fadesAt: nil) == "Snow")
  }
}
