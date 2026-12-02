import XCTest

/// The simulator has no hand tracking, so these play through the accessibility throw
/// (look, pinch and hold, let go: the board's "Hold to throw") and the buttons on the pitch.
final class VisionTests: XCTestCase {
  override func setUp() { continueAfterFailure = false }

  /// Review pictures: XCUIScreen gives no picture of a visionOS simulator, so with
  /// TEST_RUNNER_VISION_SHOTS set this asks a watcher on the Mac (docs/VISIONOS.md) to take
  /// one with `simctl io screenshot`, and waits for it.
  private func shot(_ name: String) {
    guard let dir = ProcessInfo.processInfo.environment["VISION_SHOTS"] else { return }
    let request = URL(fileURLWithPath: dir).appendingPathComponent(name + ".request")
    try? Data().write(to: request)
    for _ in 0..<40 where FileManager.default.fileExists(atPath: request.path) {
      Thread.sleep(forTimeInterval: 0.25)
    }
  }

  @MainActor private func launch(hold: Bool = true, extra: [String: String] = [:]) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment["VISION_TEST_SAVE"] = UUID().uuidString
    app.launchEnvironment["VISION_HOLD_TO_THROW"] = hold ? "1" : "0"
    for (k, v) in extra { app.launchEnvironment[k] = v }
    app.launch()
    return app
  }

  private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
    app.descendants(matching: .any).matching(identifier: id).firstMatch
  }

  /// One step of a match: throw if it is ours, otherwise raise, place, or skip the computer.
  /// Returns what it did.
  @MainActor @discardableResult private func step(_ app: XCUIApplication, hold seconds: Double = 1.85) -> String {
    let hold = element(app, "hold-to-throw")
    if hold.exists && hold.isHittable {
      hold.press(forDuration: seconds)
      return "throw"
    }
    for id in ["raise-end-1", "raise-end-2"] {
      let end = element(app, id)
      if end.exists && end.isHittable && end.isEnabled && !end.label.contains("not allowed") {
        end.tap()
        return "raise"
      }
    }
    let place = element(app, "place-kubb")
    if place.exists && place.isHittable && place.isEnabled {
      place.tap()
      return "place"
    }
    let skip = element(app, "skip-computer")
    if skip.exists && skip.isHittable {
      skip.tap()
      return "skip"
    }
    Thread.sleep(forTimeInterval: 0.5)
    return "wait"
  }

  @MainActor func testASoloTurnAtLifeSizeThenTheTableReplayAndInspector() throws {
    let app = launch()
    let play = element(app, "play-computer")
    XCTAssertTrue(play.waitForExistence(timeout: 30))
    shot("01-home")
    play.tap()
    element(app, "scene-day").tap()
    element(app, "level-club").tap()
    let title = element(app, "board-title")
    XCTAssertTrue(title.waitForExistence(timeout: 30))
    XCTAssertTrue(element(app, "hold-to-throw").waitForExistence(timeout: 30))
    // the throw to go, then our six batons (or the computer's turn first): a whole turn of ours
    var thrown = 0
    var steps = 0
    var backToUs = false
    var log: [String] = []
    let line = element(app, "board-line")
    while steps < 160 {
      steps += 1
      let did = step(app)
      if did == "throw" && thrown == 0 {
        // the first baton in the air
        Thread.sleep(forTimeInterval: 0.45)
        shot("02-life-size-park-mid-throw")
      }
      let now = "\(did): \(title.exists ? title.label : "-") / \(line.exists ? line.label : "-")"
      if log.last != now { log.append(now) }
      if did == "throw" {
        thrown += 1
      }
      // our opening turn (two batons, the engine's opening), the computer's turn with its
      // inkast raised by us, and the board back at our next turn
      if thrown >= 2, title.label.hasPrefix("Turn 3") {
        backToUs = true
        break
      }
    }
    let trail = log.suffix(25).joined(separator: " | ")
    XCTAssertGreaterThanOrEqual(thrown, 2, "threw \(thrown) times in \(steps) steps: \(trail)")
    XCTAssertTrue(backToUs, "board says \(title.label): \(trail)")

    // the same match on the table
    element(app, "switch-place").tap()
    XCTAssertTrue(element(app, "switch-place").waitForExistence(timeout: 20))
    Thread.sleep(forTimeInterval: 2)
    XCTAssertTrue(title.waitForExistence(timeout: 10))
    shot("03-tabletop")
    // and back to life size
    element(app, "switch-place").tap()
    Thread.sleep(forTimeInterval: 2)
    XCTAssertTrue(title.waitForExistence(timeout: 20))

    // the last throw again, slowly, then held still and inspected
    let replay = app.buttons["Replay"]
    XCTAssertTrue(replay.waitForExistence(timeout: 30))
    replay.tap()
    XCTAssertTrue(element(app, "replay-done").waitForExistence(timeout: 10))
    Thread.sleep(forTimeInterval: 1.5)
    element(app, "replay-play").tap()
    app.buttons["Inspect"].tap()
    XCTAssertTrue(element(app, "inspector-title").waitForExistence(timeout: 10))
    element(app, "toggle-contacts").tap()
    XCTAssertTrue(element(app, "surface-readout").waitForExistence(timeout: 5))
    XCTAssertTrue(element(app, "surface-readout").label.contains("friction"))
    Thread.sleep(forTimeInterval: 1.5)
    shot("06-position-inspector")
    element(app, "inspector-done").tap()
    element(app, "replay-done").tap()
    XCTAssertTrue(title.waitForExistence(timeout: 10))

    // the match is kept: a relaunch offers it again and carries on
    app.terminate()
    app.launch()
    let resume = element(app, "resume")
    XCTAssertTrue(resume.waitForExistence(timeout: 30))
    resume.tap()
    XCTAssertTrue(title.waitForExistence(timeout: 30))
    XCTAssertTrue(title.label.hasPrefix("Turn 3"), "resumed at \(title.label)")
  }

  @MainActor func testResigningEndsTheMatchAndPlaysAgain() throws {
    let app = launch()
    let play = element(app, "play-computer")
    XCTAssertTrue(play.waitForExistence(timeout: 30))
    play.tap()
    element(app, "scene-snow").tap()
    element(app, "level-kid").tap()
    let title = element(app, "board-title")
    XCTAssertTrue(title.waitForExistence(timeout: 30))
    element(app, "more").tap()
    app.buttons["Resign"].tap()
    element(app, "confirm-resign").tap()
    let won = NSPredicate(format: "label ENDSWITH %@", " wins")
    XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: won, object: title)], timeout: 30), .completed,
                   "board says \(title.label)")
    app.buttons["Play again"].tap()
    let fresh = NSPredicate(format: "NOT (label ENDSWITH %@)", " wins")
    XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: fresh, object: title)], timeout: 30), .completed)
  }

  /// The tracked-hand path at life size, fed one natural underhand swing (the simulator has
  /// no hands: VISION_FAKE_SWING): the pinch at the wood takes it, the swing is the stroke,
  /// opening the fingers throws, and the throw lands with a verdict.
  @MainActor func testATrackedSwingThrows() throws {
    let app = launch(hold: false, extra: ["VISION_FAKE_SWING": "1"])
    let practice = element(app, "practice")
    XCTAssertTrue(practice.waitForExistence(timeout: 30))
    practice.tap()
    element(app, "scene-day").tap()
    let line = element(app, "board-line")
    XCTAssertTrue(line.waitForExistence(timeout: 30))
    let landed = NSPredicate(format: "label != %@ AND label != %@", "Throw at a kubb", "")
    XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: landed, object: line)], timeout: 30), .completed)
    print("tracked swing verdict: \(line.label)")
    XCTAssertFalse(line.label.contains("SLOW"), line.label)
  }

  /// Without Throw by holding, the wood waits at the table's near edge for a pinch.
  @MainActor func testTheTableOffersTheWood() throws {
    let app = launch(hold: false)
    let practice = element(app, "practice")
    XCTAssertTrue(practice.waitForExistence(timeout: 30))
    practice.tap()
    element(app, "scene-tournament").tap()
    let switchPlace = element(app, "switch-place")
    XCTAssertTrue(switchPlace.waitForExistence(timeout: 30))
    XCTAssertFalse(element(app, "hold-to-throw").exists)
    switchPlace.tap()
    XCTAssertTrue(element(app, "board-title").waitForExistence(timeout: 20))
    Thread.sleep(forTimeInterval: 2)
    shot("03b-tabletop-wood")
  }

  @MainActor func testInspectASet() throws {
    let app = launch(hold: false)
    let open = element(app, "inspect-set")
    XCTAssertTrue(open.waitForExistence(timeout: 30))
    open.tap()
    element(app, "scene-neon").tap()
    let numbers = element(app, "set-numbers")
    XCTAssertTrue(numbers.waitForExistence(timeout: 20))
    XCTAssertTrue(numbers.label.contains("90") || app.staticTexts["90 × 90 × 300 mm"].exists)
    Thread.sleep(forTimeInterval: 1)
    shot("05-set-inspector")
  }

  /// Every scene the engine offers opens at life size, with its own ground and set.
  @MainActor func testEveryScenePractises() throws {
    let app = launch()
    let practice = element(app, "practice")
    XCTAssertTrue(practice.waitForExistence(timeout: 30))
    for id in ["day", "beach", "night", "tournament", "court", "snow", "bw", "neon", "mars"] {
      XCTAssertTrue(practice.waitForExistence(timeout: 20), id)
      practice.tap()
      element(app, "scene-\(id)").tap()
      let scene = element(app, "board-scene")
      XCTAssertTrue(element(app, "hold-to-throw").waitForExistence(timeout: 30), id)
      Thread.sleep(forTimeInterval: 1.5)
      shot("07-scene-\(id)")
      XCTAssertFalse(scene.label.isEmpty)
      element(app, "more").tap()
      app.buttons["Home"].tap()
    }
  }

  @MainActor func testTechnoPractice() throws {
    let app = launch()
    let practice = element(app, "practice")
    XCTAssertTrue(practice.waitForExistence(timeout: 30))
    practice.tap()
    element(app, "scene-neon").tap()
    let hold = element(app, "hold-to-throw")
    XCTAssertTrue(hold.waitForExistence(timeout: 30))
    hold.press(forDuration: 1.85)
    Thread.sleep(forTimeInterval: 1.2)
    shot("04-techno")
    let line = element(app, "board-line")
    let landed = NSPredicate(format: "label != %@ AND label != %@", "Throw at a kubb", "")
    XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: landed, object: line)], timeout: 20), .completed)
  }
}
