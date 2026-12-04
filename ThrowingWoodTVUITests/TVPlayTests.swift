import XCTest

/// The TV's own match against the computer (docs/TVOS.md "Playing on the TV"). The
/// simulator's remote has no clickpad to swipe (the kit's CouchSoloFirstThrowTests throw
/// the first baton from the pad); here the play screen takes the remote's presses and lets
/// go of it with Menu.
final class TVPlayTests: XCTestCase {
  @MainActor func testPlayTheComputerTakesTheRemote() {
    let app = XCUIApplication()
    // measured already, so the match opens on its first throw, not the latency check
    app.launchArguments += ["-tv.latency", "<real>0.05</real>"]
    app.launch()
    let play = app.buttons["tv-play-computer"].firstMatch
    XCTAssertTrue(play.waitForExistence(timeout: 30))
    XCTAssertTrue(focus(app, on: play))
    XCUIRemote.shared.press(.select)

    let meter = app.otherElements["tv-meter"].firstMatch
    XCTAssertTrue(meter.waitForExistence(timeout: 20), "the throw's meter waits for the swipe")
    XCTAssertTrue(meter.label.contains("SWIPE DOWN TO THROW"), meter.label)
    XCTAssertTrue(app.staticTexts["Turn 1 · baton 1 of 1"].exists)
    let help = app.staticTexts["Left and right: the target · Up and down: the arc"]
    XCTAssertTrue(help.exists)

    // a click where nothing is thrown says how to throw
    XCUIRemote.shared.press(.select)
    XCTAssertTrue(app.staticTexts["Swipe down on the clickpad to pull back."].waitForExistence(timeout: 5))

    // Menu once asks, twice leaves for the start
    XCUIRemote.shared.press(.menu)
    XCTAssertTrue(app.staticTexts["Press Menu again to leave."].waitForExistence(timeout: 5))
    XCUIRemote.shared.press(.menu)
    XCTAssertTrue(play.waitForExistence(timeout: 10), "back at the start")
  }
}
