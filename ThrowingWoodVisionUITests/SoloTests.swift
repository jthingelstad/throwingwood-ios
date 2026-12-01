import XCTest

final class SoloTests: XCTestCase {
  @MainActor func testSoloMatchSurvivesRelaunchAndKeepsItsFinishedSheet() throws {
    let app = XCUIApplication()
    app.launchEnvironment["VISION_TEST_SAVE"] = UUID().uuidString
    app.launch()
    let menu = app.buttons["Play"]
    XCTAssertTrue(menu.waitForExistence(timeout: 20))
    menu.tap()
    app.buttons["Play the computer"].tap()
    app.buttons["solo-option-togo"].tap()
    app.buttons["Off"].tap()
    app.buttons["Start solo match"].tap()
    menu.tap()
    app.buttons["Score sheet"].tap()
    XCTAssertTrue(app.buttons["Share notation"].waitForExistence(timeout: 10))
    app.terminate()
    app.launch()
    XCTAssertTrue(menu.waitForExistence(timeout: 20))
    menu.tap()
    app.buttons["Resign…"].tap()
    app.buttons["Keep playing"].tap()
    menu.tap()
    app.buttons["Resign…"].tap()
    app.buttons["Resign match"].tap()
    XCTAssertTrue(app.buttons["Play again"].waitForExistence(timeout: 20))
    app.buttons["Score sheet"].tap()
    XCTAssertTrue(app.buttons["Share notation"].waitForExistence(timeout: 5))
    app.buttons["Back to pitch"].tap()
    app.terminate()
    app.launch()
    XCTAssertTrue(app.buttons["Play again"].waitForExistence(timeout: 20))
    app.buttons["Play again"].tap()
    XCTAssertTrue(app.buttons["Start solo match"].waitForExistence(timeout: 10))
  }
}
