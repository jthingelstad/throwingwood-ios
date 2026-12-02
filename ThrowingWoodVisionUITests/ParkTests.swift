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
    app.buttons["Play"].tap()
    app.buttons["Watch the shot"].tap()
    XCTAssertTrue(app.buttons["Play shot"].waitForExistence(timeout: 10))
    XCTAssertFalse(trial.exists)
    XCTAssertFalse(app.buttons["Throw"].exists)
    app.buttons["Back to game"].tap()
    XCTAssertTrue(hint.waitForExistence(timeout: 10))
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

  @MainActor func testWatchTheShotFromBothSidesAndReturnToTheSameRaise() throws {
    let app = XCUIApplication()
    app.launchEnvironment["VISION_TEST_SAVE"] = UUID().uuidString
    app.launchEnvironment["VISION_REPLAY_PROBE"] = "1"
    app.launch()
    let menu = app.buttons["Play"]
    XCTAssertTrue(menu.waitForExistence(timeout: 20))
    menu.tap()
    app.buttons["Choose a raise"].tap()
    let raise = app.buttons["Raise end 1"]
    XCTAssertTrue(raise.waitForExistence(timeout: 10))
    let hash = app.staticTexts["game-hash"].label
    XCTAssertFalse(hash.isEmpty)
    menu.tap()
    app.buttons["Watch the shot"].tap()
    let start = app.buttons["Play shot"]
    XCTAssertTrue(start.waitForExistence(timeout: 15))
    XCTAssertEqual(app.staticTexts["replay-hash"].label, "dc4e4d41")
    start.tap()
    app.buttons["Pause"].tap()
    let resume = app.buttons["Resume"]
    XCTAssertTrue(resume.exists)
    app.buttons["Target side"].tap()
    XCTAssertTrue(resume.exists)
    resume.tap()
    let verdict = app.staticTexts["3 DOWN"]
    XCTAssertTrue(verdict.waitForExistence(timeout: 25))
    app.buttons["Throwing line"].tap()
    app.buttons["Replay"].tap()
    XCTAssertTrue(verdict.waitForExistence(timeout: 25))
    app.buttons["Back to game"].tap()
    XCTAssertTrue(raise.waitForExistence(timeout: 15))
    XCTAssertTrue(app.buttons["Throwing line"].exists)
    XCTAssertEqual(app.staticTexts["game-hash"].label, hash)

    app.buttons["Throwing line"].tap()
    XCTAssertTrue(app.buttons["Return to tabletop"].waitForExistence(timeout: 15))
    menu.tap()
    app.buttons["Watch the shot"].tap()
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    app.buttons["Target side"].tap()
    app.buttons["Back to game"].tap()
    XCTAssertTrue(raise.waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["Return to tabletop"].exists)
    XCTAssertEqual(app.staticTexts["game-hash"].label, hash)
  }

  @MainActor func testParkPositions() throws {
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
    app.buttons["Drill the group"].tap()
    XCTAssertTrue(app.staticTexts["Pull down and let go"].waitForExistence(timeout: 5))
  }
}
