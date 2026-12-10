import KubbPitch
import Testing

@testable import KubbRenderer

/// The Apple TV's 2.1.2 words (the canvas's Devices board and the Pin board's frame 5):
/// the home, Playing now's rows, the lobby and the PIN under the QR code.
@Suite struct TVWordsTests {
  @Test func theHomeSaysTheBoardsWords() {
    #expect(TVHomeWords.host == "START A PITCH HERE")
    #expect(TVHomeWords.playBot == "PLAY A BOT")
    #expect(TVHomeWords.practice == "PRACTICE")
    #expect(TVHomeWords.checkRemote == "CHECK THE REMOTE")
    #expect(TVHomeWords.playingNow(screen: "TV") == "PLAYING NOW · WATCH ON THE TV")
    #expect(TVHomeWords.playingNow(screen: "iPad") == "PLAYING NOW · WATCH ON THE IPAD")
    #expect(SceneWords.play("Snow") == "PLAY SNOW")
    #expect(TVHomeWords.startOn("Snow") == "START ON SNOW")
    #expect(TVHomeWords.practiceOn("Black & White") == "PRACTICE ON BLACK & WHITE")
  }

  @Test func aGameUnderWayIsItsSceneAndScore() {
    let list = OpenList(
      now: 0, games: [],
      house: [
        HousePitch(pitch: "HOUSECLUB001", level: "club", players: 2, watchers: 0, playing: true),
        HousePitch(pitch: "HOUSEBEGIN01", level: "beginner", players: 0, watchers: 0, playing: false),
      ],
      join: [],
      watch: [
        ListedGame(
          pitch: "K7Q2XBM49HFT", players: 4, seats: 12, free: 8, level: nil, country: nil, score: (3, 2), scene: "mars"),
        ListedGame(
          pitch: "FROSTY000001", players: 1, seats: 12, free: 11, level: "club", country: nil, score: (1, 0),
          scene: "snow"),
        // a PIN: the TV never types one, so it is not offered
        ListedGame(
          pitch: "LOCKED000001", players: 2, seats: 12, free: 10, level: nil, country: nil, score: (0, 0), scene: "day",
          pin: true),
      ])
    let rows = TVHomeWords.rows(list, houseNames: ["club": "Club House"])
    #expect(rows.map(\.pitch) == ["K7Q2XBM49HFT", "FROSTY000001", "HOUSECLUB001"])
    #expect(rows[0].title == "Mars")
    #expect(rows[0].line == "3 · 2 · 4 players")
    #expect(rows[0].scene == "mars")
    #expect(rows[1].line == "1 · 0 · Club Bots · 1 player")
    #expect(rows[2].title == "Club House")
    #expect(rows[2].line == "Park · Club Bots")
    #expect(rows[2].house)
    // a house with nobody on it is not playing now; no name: its level's
    #expect(TVHomeWords.rows(list, houseNames: [:]).last?.title == "Club House")
    #expect(TVHomeWords.rows(list, houseNames: [:], limit: 1).count == 1)
  }

  @Test func aSceneTheTVDoesNotKnowIsAPitch() {
    let list = OpenList(
      now: 0, games: [], join: [],
      watch: [ListedGame(pitch: "ABCDABCDABCD", players: 2, seats: 12, free: 10, level: "mixed", country: nil, score: nil)])
    let row = TVHomeWords.rows(list, houseNames: [:])[0]
    #expect(row.title == PlayingNow.aPitch)
    #expect(row.scene == "day")
    #expect(row.line == "Bots · 2 players")
  }

  @Test func theLobbySaysTheBoardsWords() {
    #expect(TVLobbyBoardWords.kicker(scene: "Snow", screen: "TV", watching: false) == "PITCH ON THIS TV · SNOW")
    #expect(TVLobbyBoardWords.kicker(scene: "Park", screen: "TV", watching: true) == "WATCHING ON THIS TV · PARK")
    #expect(TVLobbyBoardWords.emptySideBot("club") == "Club Bot")
    #expect(TVLobbyBoardWords.emptySideBot(nil) == "Bot")
    #expect(TVLobbyBoardWords.openSeat == "Open seat")
    #expect(TVLobbyBoardWords.scan == "Scan to join with your phone")
    #expect(TVLobbyBoardWords.start == "START")
  }

  @Test func thePinShowsUnderTheCodeUntilHidden() {
    #expect(TVPinWords.kicker("Frosty Lantern") == "FROSTY LANTERN · JOIN ON YOUR PHONE")
    #expect(TVPinWords.kicker(nil) == "JOIN ON YOUR PHONE")
    var state = TVPinState()
    #expect(state.block(on: false, digits: "4827") == .none)
    #expect(state.block(on: true, digits: "4827") == .pin(big: "PIN 4827", line: "Scan the code, then type the PIN."))
    #expect(state.block(on: true, digits: nil) == .unknown(TVPinWords.notKnown))
    #expect(state.toggleTitle(on: true, digits: "4827") == "HIDE PIN")
    #expect(state.toggleTitle(on: true, digits: nil) == nil)
    #expect(state.toggleTitle(on: false, digits: "4827") == nil)
    state.toggle()
    #expect(state.block(on: true, digits: "4827") == .pin(big: "PIN · · · ·", line: TVPinWords.hiddenLine))
    #expect(state.toggleTitle(on: true, digits: "4827") == "SHOW PIN")
    state.toggle()
    #expect(state.shown)
  }

  @Test func aFreshPinIsFourNumbersNobodyGuesses() {
    #expect(TVPinState.guessable("1111"))
    #expect(TVPinState.guessable("1234"))
    #expect(TVPinState.guessable("9876"))
    #expect(!TVPinState.guessable("4827"))
    for _ in 0..<500 {
      let pin = TVPinState.fresh(not: "4827")
      #expect(PinWords.isPin(pin))
      #expect(pin != "4827")
      #expect(!TVPinState.guessable(pin))
    }
  }
}
