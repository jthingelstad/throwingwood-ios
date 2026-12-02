import XCTest

/// Everything the remote did before attract mode still works from it (docs/TVOS.md
/// "Attract mode"): hosting by hand (the screensaver's pitch, with no countdown), the open
/// games list, and watching a pitch by its code. Needs tools/tv-crossplay.mjs.
final class RemoteTests: XCTestCase {
  struct Peer: Decodable { let port: Int }
  struct Hosted: Decodable { let code: String }

  @MainActor func testTheRemoteStillDoesEverything() async throws {
    let env = ProcessInfo.processInfo.environment
    guard let port = env["TV_BROWSER_PEER"].flatMap(UInt16.init) else {
      throw XCTSkip("Start tools/tv-crossplay.mjs for its local pitch server.")
    }
    let base = try XCTUnwrap(URL(string: "http://127.0.0.1:\(port)"))
    func post(_ path: String, _ items: [String: String] = [:]) async throws -> Data {
      var r = URLRequest(url: base.appending(path: path).appending(queryItems: items.map { .init(name: $0.key, value: $0.value) }))
      r.httpMethod = "POST"
      return try await URLSession.shared.data(for: r).0
    }
    let shots = env["TV_SHOTS"].map { URL(fileURLWithPath: $0) }
    func shot(_ name: String) {
      guard let shots else { return }
      try? FileManager.default.createDirectory(at: shots, withIntermediateDirectories: true)
      try? XCUIScreen.main.screenshot().pngRepresentation.write(to: shots.appending(path: name + ".png"))
    }
    let (data, _) = try await URLSession.shared.data(from: base.appending(path: "state"))
    let peer = try JSONDecoder().decode(Peer.self, from: data)
    let app = XCUIApplication()
    app.launchEnvironment["PITCH_DEV_PORT"] = String(peer.port)
    app.launchEnvironment["API_DEV_PORT"] = String(peer.port)
    app.launchEnvironment["TV_PITCH_PROBE"] = "1"
    app.launch()

    // from the screensaver: a press wakes the menu, a second starts the pitch by hand
    let host = app.buttons["Start a pitch for this TV"]
    XCTAssertTrue(host.waitForExistence(timeout: 30))
    let cover = app.buttons["screensaver"]
    XCTAssertTrue(cover.waitForExistence(timeout: 40))
    let shown = app.staticTexts["attract-code"]
    XCTAssertTrue(shown.waitForExistence(timeout: 60))
    let screensaverCode = shown.label
    XCUIRemote.shared.press(.select)
    XCTAssertTrue(eventually(5) { host.hasFocus })
    XCUIRemote.shared.press(.select)
    let code = app.staticTexts["pitch-code"]
    XCTAssertTrue(code.waitForExistence(timeout: 30))
    XCTAssertEqual(code.label, screensaverCode, "the screensaver's pitch, hosted by hand")
    // a phone joins: the remote starts the match, not a countdown
    _ = try await post("join", ["code": code.label, "side": "A", "slot": "1"])
    let start = app.buttons["START MATCH"]
    XCTAssertTrue(eventually(60) { start.isEnabled })
    try await Task.sleep(for: .seconds(25))
    XCTAssertFalse(app.descendants(matching: .any)["kiosk-countdown"].exists, "no countdown on a pitch hosted by hand")
    XCTAssertFalse(app.staticTexts["pitch-probe"].exists, "nothing started by itself")
    shot("11-hosted-by-hand")
    XCUIRemote.shared.press(.select)
    XCTAssertTrue(app.staticTexts["pitch-probe"].waitForExistence(timeout: 30), "START MATCH from the remote")
    _ = try await post("leave", ["slot": "1"])
    XCUIRemote.shared.press(.menu)
    XCTAssertTrue(host.waitForExistence(timeout: 20), "LEAVE with the remote's Menu: the start menu")

    // the open games list, and a pitch watched by its code
    let watch = app.buttons["Watch an open game"]
    XCTAssertTrue(focus(app, on: watch))
    XCUIRemote.shared.press(.select)
    let field = app.textFields.firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 20))
    shot("12-open-games")
    let hosted = try JSONDecoder().decode(Hosted.self, from: try await post("host"))
    XCTAssertTrue(focus(app, on: field))
    XCUIRemote.shared.press(.select)
    field.typeText(hosted.code)
    XCUIRemote.shared.press(.menu)
    let watchCode = app.buttons["WATCH THIS CODE"]
    XCTAssertTrue(eventually(10) { watchCode.isEnabled })
    XCTAssertTrue(focus(app, on: watchCode))
    XCUIRemote.shared.press(.select)
    XCTAssertTrue(app.staticTexts["Watching"].waitForExistence(timeout: 30), "watching the browser's pitch")
    XCTAssertEqual(app.staticTexts["pitch-code"].label, hosted.code)
    shot("13-watching-a-code")
    XCUIRemote.shared.press(.menu)
    XCTAssertTrue(host.waitForExistence(timeout: 20))
    _ = try await post("leave", ["slot": "9"])
  }
}
