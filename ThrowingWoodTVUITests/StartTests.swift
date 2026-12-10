import XCTest

final class StartTests: XCTestCase {
  /// The start screen (the Devices board): a pitch here, a bot, practice, the remote, and
  /// what is playing now, read from a couch.
  @MainActor func testStartScreen() {
    let app = XCUIApplication()
    app.launch()
    XCTAssertTrue(app.buttons["display-host"].waitForExistence(timeout: 20))
    XCTAssertEqual(app.buttons["display-host"].label, "START A PITCH HERE")
    XCTAssertTrue(app.buttons["tv-play-computer"].exists)
    XCTAssertTrue(app.buttons["tv-practice"].exists)
    XCTAssertTrue(app.buttons["tv-check-remote"].exists)
    XCTAssertTrue(app.buttons["display-watch-code"].exists)
  }

  /// Scene first: PLAY A BOT opens the scene picker with the bot's level; Menu closes it.
  @MainActor func testPlayABotOpensTheScenePicker() {
    let app = XCUIApplication()
    app.launch()
    let play = app.buttons["tv-play-computer"].firstMatch
    XCTAssertTrue(play.waitForExistence(timeout: 20))
    XCTAssertTrue(focus(app, on: play))
    XCUIRemote.shared.press(.select)
    XCTAssertTrue(app.buttons["scene-go"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["level-club"].exists)
    XCUIRemote.shared.press(.menu)
    XCTAssertTrue(eventually(10) { !app.buttons["scene-go"].exists && play.exists })
  }
}
