import XCTest

final class CrossplayTests: XCTestCase {
  struct Peer: Decodable {
    let code: String
    let apiPort: Int
    let port: Int
    let seq: Int
    let hash: String
  }

  /// The browser peer serves only its local pitch code and committed head.
  @MainActor func testJoinBrowserThrowAndWatch() async throws {
    guard let port = ProcessInfo.processInfo.environment["VISION_BROWSER_PEER"].flatMap(UInt16.init) else {
      throw XCTSkip("Start the loopback browser peer to exercise cross-play.")
    }
    let url = try XCTUnwrap(URL(string: "http://127.0.0.1:\(port)/state"))
    func peer() async throws -> Peer {
      let (data, _) = try await URLSession.shared.data(from: url)
      return try JSONDecoder().decode(Peer.self, from: data)
    }
    let initial = try await peer()
    let app = XCUIApplication()
    app.launchEnvironment["PITCH_DEV_PORT"] = String(initial.port)
    app.launchEnvironment["API_DEV_PORT"] = String(initial.apiPort)
    app.launchEnvironment["VISION_PITCH_PROBE"] = "1"
    app.launch()
    func enter(watch: Bool) {
      let play = app.buttons["Play"]
      XCTAssertTrue(play.waitForExistence(timeout: 20))
      play.tap()
      app.buttons["Play online"].tap()
      let field = app.textFields["Pitch code or link"]
      XCTAssertTrue(field.waitForExistence(timeout: 5))
      if (field.value as? String) != initial.code {
        field.tap()
        field.typeText(initial.code + "\n")
      }
      app.buttons[watch ? "Watch" : "Join"].tap()
    }
    enter(watch: false)
    let join = app.buttons["Join team B"]
    XCTAssertTrue(join.waitForExistence(timeout: 25))
    join.tap()
    let probe = app.staticTexts["pitch-probe"]
    XCTAssertTrue(probe.waitForExistence(timeout: 30))
    var head = try await peer()
    for _ in 0..<100 where head.seq < 1 {
      try await Task.sleep(for: .milliseconds(200))
      head = try await peer()
    }
    XCTAssertEqual(head.seq, 1)
    let expected = "\(head.seq) \(head.hash)"
    XCTAssertTrue(probe.wait(for: \.label, toEqual: expected, timeout: 30))
    app.buttons["Leave pitch"].tap()
    enter(watch: true)
    XCTAssertTrue(app.staticTexts["Watching"].waitForExistence(timeout: 20))
    XCTAssertTrue(probe.wait(for: \.label, toEqual: expected, timeout: 25))
    XCTAssertFalse(app.staticTexts["Pull down, flick up, release"].exists)
    XCTAssertFalse(app.buttons["Arm throw"].exists)
    app.buttons["Leave pitch"].tap()
    XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 10))
  }
}
