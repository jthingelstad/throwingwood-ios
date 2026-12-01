import XCTest

final class ParkTests: XCTestCase {
  @MainActor func testCampingPracticeAtTheThrowingLine() throws {
    try throwInPractice("Camping")
  }

  @MainActor func testTournamentPracticeAtTheThrowingLine() throws {
    try throwInPractice("Tournament")
  }

  @MainActor private func throwInPractice(_ venue: String) throws {
    let app = XCUIApplication()
    app.launchEnvironment["VISION_TEST_SAVE"] = UUID().uuidString
    app.launchEnvironment["VISION_CONTROL_PROBE"] = "1"
    app.launch()
    let play = app.buttons["Play"]
    XCTAssertTrue(play.waitForExistence(timeout: 20))
    play.tap()
    app.buttons["Practice"].tap()
    XCTAssertTrue(app.buttons["Mars"].waitForExistence(timeout: 5))
    app.buttons[venue].tap()
    XCTAssertTrue(app.staticTexts[venue].waitForExistence(timeout: 10))
    app.buttons["Throwing line"].tap()
    XCTAssertTrue(app.buttons["Return to tabletop"].waitForExistence(timeout: 15))
    let status = app.staticTexts["throw-result"]
    app.buttons["Throw"].tap()
    let changed = NSPredicate(format: "exists == true AND label != %@", "Waiting for result")
    let result = XCTNSPredicateExpectation(predicate: changed, object: status)
    XCTAssertEqual(XCTWaiter.wait(for: [result], timeout: 25), .completed)
    app.buttons["Return to tabletop"].tap()
    XCTAssertTrue(app.buttons["Throwing line"].waitForExistence(timeout: 15))
    XCTAssertTrue(app.staticTexts[venue].exists)
  }

  @MainActor func testThrowButtonCommitsAndThrowingLineReplacesTabletop() throws {
    let app = XCUIApplication()
    app.launchEnvironment["VISION_TEST_SAVE"] = UUID().uuidString
    app.launchEnvironment["VISION_CONTROL_PROBE"] = "1"
    app.launch()
    let start = app.buttons["Throw"]
    XCTAssertTrue(start.waitForExistence(timeout: 20))
    start.tap()
    let result = app.staticTexts["throw-result"]
    let changed = NSPredicate(format: "exists == true AND label != %@", "Waiting for result")
    XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: changed, object: result)], timeout: 25), .completed)
    app.buttons["Play"].tap()
    app.buttons["Throw at the group"].tap()
    let enter = app.buttons["Throwing line"]
    enter.tap()
    let leave = app.buttons["Return to tabletop"]
    XCTAssertTrue(leave.waitForExistence(timeout: 15))
    XCTAssertFalse(enter.exists)
    app.buttons["Throw"].tap()
    XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: changed, object: result)], timeout: 25), .completed)
    let inSpace = result.label
    leave.tap()
    XCTAssertTrue(enter.waitForExistence(timeout: 15))
    XCTAssertFalse(leave.exists)
    XCTAssertEqual(result.label, inSpace)
  }

  @MainActor func testDirectTrialCarriesFromTabletopToThrowingLine() throws {
    let app = XCUIApplication()
    app.launchEnvironment["VISION_TEST_SAVE"] = UUID().uuidString
    app.launchEnvironment["VISION_CONTROL_PROBE"] = "1"
    app.launch()
    let trial = app.descendants(matching: .any).matching(identifier: "direct-trial").firstMatch
    let pull = app.staticTexts["Pull down and let go"]
    let hint = app.staticTexts["direct-hint"]
    XCTAssertTrue(trial.waitForExistence(timeout: 20))
    if hint.exists { trial.tap() }
    XCTAssertTrue(pull.waitForExistence(timeout: 5))
    trial.tap()
    XCTAssertTrue(hint.wait(for: \.label, toEqual: "Pinch the pitch or wood, draw down, then swing up and open your fingers.", timeout: 5))
    app.buttons["Throwing line"].tap()
    let leave = app.buttons["Return to tabletop"]
    XCTAssertTrue(leave.waitForExistence(timeout: 15))
    XCTAssertTrue(hint.wait(for: \.label, toEqual: "Pinch the wood, draw back, swing forward and open your fingers.", timeout: 5))
    app.buttons["Throw"].tap()
    let result = app.staticTexts["throw-result"]
    let changed = NSPredicate(format: "exists == true AND label != %@", "Waiting for result")
    XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: changed, object: result)], timeout: 25), .completed)
    leave.tap()
    XCTAssertTrue(trial.waitForExistence(timeout: 15))
    trial.tap()
    XCTAssertTrue(pull.waitForExistence(timeout: 10))
  }

  @MainActor func testPullPadThrowsWhenReleased() throws {
    let app = XCUIApplication()
    app.launchEnvironment["VISION_TEST_SAVE"] = UUID().uuidString
    app.launchEnvironment["VISION_CONTROL_PROBE"] = "1"
    app.launch()
    let pad = app.staticTexts["Pull down and let go"]
    XCTAssertTrue(pad.waitForExistence(timeout: 20))
    let from = pad.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
    let to = from.withOffset(CGVector(dx: 0, dy: 55))
    from.press(forDuration: 0.15, thenDragTo: to)
    let result = app.staticTexts["throw-result"]
    let changed = NSPredicate(format: "exists == true AND label != %@", "Waiting for result")
    XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: changed, object: result)], timeout: 25), .completed)
  }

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
    XCTAssertTrue(app.staticTexts["Pull down and let go"].waitForExistence(timeout: 5))
  }
}
