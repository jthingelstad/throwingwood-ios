import Foundation
import Testing

@testable import KubbPitch

/// Your pitches and a pitch's card (3.0; the web's src/ui/playing-now.js,
/// src/ui/pitch-card.js, account.js `topPlayed` and finding.js `dayWords`, `cardOf`).
@Suite struct PitchCardTests {
  static func record(_ fields: String) throws -> PitchRecord {
    try #require(PitchRecord.read(try JSONNode.parse(#"{"code":"abcdefghjkmn","#.dropLast() + "," + fields + "}")))
  }

  @Test func theWordsAreTheWebs() throws {
    #expect(YourPitchesWords.title == "Your pitches" && YourPitchesWords.made == "YOURS")
    #expect(PitchCardWords.stakesTitle("Kelp Cove") == "Pull up stakes on Kelp Cove?")
    #expect(PitchCardWords.keep == "KEEP IT" && PitchCardWords.stakes == "PULL UP STAKES")
    #expect(PitchCardWords.games(0) == "No games played here yet")
    #expect(PitchCardWords.games(1) == "1 game played here" && PitchCardWords.games(7) == "7 games played here")
    let nearby = try Self.record(#""mode":"nearby""#)
    #expect(PitchCardWords.line(nearby, sceneName: "Beach") == "Beach · Open, nearby")
    #expect(PitchCardWords.line(try Self.record(#""quick":true"#), sceneName: nil) == "Quick Pitch")
    #expect(PitchCardWords.line(try Self.record(#""mode":"x""#), sceneName: nil) == "")
  }

  @Test func theDayIsSaidAsTheWebSaysIt() {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "America/Chicago")!
    // Wednesday 10 December 2026, noon in Chicago
    let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12))!
    let ms = { (d: Int, h: Int) in
      Int(cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h))!.timeIntervalSince1970 * 1000)
    }
    #expect(YourPitchesWords.dayWords(ms: ms(10, 1), now: now, calendar: cal) == "today")
    #expect(YourPitchesWords.dayWords(ms: ms(9, 23), now: now, calendar: cal) == "yesterday")
    #expect(YourPitchesWords.dayWords(ms: ms(6, 12), now: now, calendar: cal) == "Sunday")
    #expect(YourPitchesWords.dayWords(ms: ms(3, 12), now: now, calendar: cal) == "3 Dec")
  }

  @Test func eachRowSaysItsLastGameAndYourPlays() throws {
    let now = Date()
    let ms = Int(now.timeIntervalSince1970 * 1000)
    #expect(YourPitchesWords.line(try Self.record(#""plays":0"#)) == "No games yet")
    #expect(YourPitchesWords.line(try Self.record(#""last":\#(ms),"plays":1"#), now: now) == "Last game today · you played 1")
    #expect(YourPitchesWords.line(try Self.record(#""last":\#(ms),"plays":4"#), now: now) == "Last game today · you played 4")
  }

  @Test func theTopThreeByYourGamesThenTheLatest() throws {
    let list = try [
      Self.record(#""name":"A","plays":2,"last":5"#), Self.record(#""name":"B","plays":9,"last":1"#),
      Self.record(#""name":"C","plays":0,"last":9"#), Self.record(#""name":"D","plays":2,"last":8"#),
      Self.record(#""name":"E","plays":1,"last":9"#),
    ]
    #expect(YourPitchesWords.topPlayed(list).map(\.name) == ["B", "D", "A"])
    #expect(YourPitchesWords.topPlayed([list[2]]).isEmpty, "never played on: no row")
  }

  @Test func aCardsPitchesAreReadAsStrictlyAsTheWeb() throws {
    let long = String(repeating: "x", count: 81)
    let node = try JSONNode.parse(
      #"{"card":{"signedIn":true,"name":"Salty Moss","king":"snow","country":"SE","pitches":["Kelp Cove","",7,"\#(long)","Frosty Lantern","Brave Birch","Salty Dock"]}}"#)
    #expect(MemberCard.of(node)?.pitches == ["Kelp Cove", "Frosty Lantern", "Brave Birch"])
    let none = try JSONNode.parse(#"{"card":{"signedIn":true,"name":"Salty Moss","pitches":"Kelp Cove"}}"#)
    #expect(MemberCard.of(none)?.pitches == [])
  }

  @Test func aPulledUpRecordIsFadedAndOtherwiseTheSame() throws {
    let p = try Self.record(#""name":"Kelp Cove","mine":true,"games":3"#)
    let gone = p.fadedNow(Date(timeIntervalSince1970: 2))
    #expect(gone.faded == 2000 && gone.name == "Kelp Cove" && gone.mine && gone.games == 3)
  }
}
