import XCTest

final class ParkTests: XCTestCase {
  @MainActor func testParkPositionsAndRecordedThrow() throws {
    let app = XCUIApplication()
    app.launch()
    let play = app.buttons["Play"]
    XCTAssertTrue(play.waitForExistence(timeout: 20))
    play.tap()
    app.buttons["Choose a raise"].tap()
    let firstEnd = app.buttons["Raise end 1"]
    XCTAssertTrue(firstEnd.waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["Raise end 2"].isEnabled)
    firstEnd.tap()
    play.tap()
    app.buttons["Watch the shot"].tap()
    XCTAssertTrue(app.staticTexts["3 DOWN"].waitForExistence(timeout: 15))
    play.tap()
    app.buttons["Drill the group"].tap()
    XCTAssertTrue(app.staticTexts["Pull down, flick up, release"].waitForExistence(timeout: 5))
  }
}
