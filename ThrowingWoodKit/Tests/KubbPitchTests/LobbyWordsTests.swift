import Foundation
import Testing

@testable import KubbPitch

/// The lobby's words (3.0 polish), the web's src/ui/lobby.js `headFacts`, `gameLine` and
/// `watchingLine`, case for case.
struct LobbyWordsTests {
  @Test func theHeadSaysThePitch() {
    let lasting = LobbyWords.headFacts(scene: "Beach", mode: .nearby, pin: true, quick: false, house: nil)
    #expect(lasting.words == "Beach · Nearby" && lasting.pin)
    let quick = LobbyWords.headFacts(scene: "Park", mode: .open, pin: true, quick: true, house: nil)
    #expect(quick.words == "Park · today only" && !quick.pin)
    let house = LobbyWords.headFacts(scene: "Park", mode: nil, pin: false, quick: false, house: "club")
    #expect(house.words == "Park · House · Club" && !house.pin)
    #expect(LobbyWords.headFacts(scene: "Snow", mode: nil, pin: false, quick: false, house: nil).words == "Snow")
  }

  @Test func thisGameIsOneLine() {
    let options = ["opening": "2-4-6", "raising": "hand", "wind": "off", "togo": "off"]
    #expect(LobbyWords.gameLine(options, wind: "Off", computer: nil) == "2-4-6 · raise by hand · wind off")
    let more = ["opening": "six", "raising": "auto", "wind": "light", "togo": "on"]
    #expect(
      LobbyWords.gameLine(more, wind: "Light", computer: "pro")
        == "6 batons · raise auto · wind light · throw for first · empty side: Pro Bot")
    // a Kid computer is never named (Kid is gone from the apps)
    #expect(LobbyWords.gameLine(["opening": "six"], wind: nil, computer: "kid") == "6 batons")
  }

  @Test func watchingNamesTwoThenCounts() {
    #expect(LobbyWords.watchingLine([]) == "Nobody")
    #expect(LobbyWords.watchingLine(["Lea Moss"]) == "Lea Moss")
    #expect(LobbyWords.watchingLine(["Lea Moss", "Tom Reyes"]) == "Lea Moss, Tom Reyes")
    #expect(
      LobbyWords.watchingLine(["Lea Moss", "Tom Reyes", "A", "B", "C", "D"]) == "Lea Moss, Tom Reyes and 4 more")
  }

  @Test func shortThrowsAndBots() {
    #expect(LobbyWords.throwShort(nil) == "Std" && LobbyWords.throwShort("easy") == "Easy")
    #expect(LobbyWords.throwShort("hard") == "Hard")
    #expect(LobbyWords.botName("beginner") == "Beginner Bot" && LobbyWords.botName("pro") == "Pro Bot")
    #expect(LobbyWords.full("B") == "TEAM B IS FULL" && LobbyWords.join("A") == "JOIN A")
  }
}
