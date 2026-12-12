import XCTest

/// The pitch lobby as drawn (3.0 polish, the Lobby and LobbySheets boards): six a side with
/// invented players and bots, the head, a person's sheet, a guest's, a bot's, the
/// watchers and the host's options. It needs a pitch server on this Mac: the web's
/// `npm run dev` in backend/pitch-server (127.0.0.1:8797), named on the xcodebuild line
/// with `TEST_RUNNER_PITCH_DEV_PORT=8797`; without one it is skipped. Nothing else is
/// asked of any service (the api points at port 1). `TEST_RUNNER_TW_SHOTS_DIR=<folder>`
/// also saves the pictures.
@MainActor final class LobbyTests: XCTestCase {
  private func launch(_ env: [String: String] = [:]) throws -> XCUIApplication {
    let port = ProcessInfo.processInfo.environment["PITCH_DEV_PORT"] ?? ""
    try XCTSkipIf(port.isEmpty, "no local pitch server")
    let app = XCUIApplication()
    app.launchEnvironment["SOCIAL"] = "accounts,pitches"
    app.launchEnvironment["REVIEW_ACCOUNT"] = "Marta Lindqvist"
    app.launchEnvironment["PITCH_DEV_PORT"] = port
    app.launchEnvironment["API_DEV_PORT"] = "1"
    app.launchEnvironment["REELS_DEV_PORT"] = "1"
    app.launchEnvironment["ONLINE_REVIEW"] = "host"
    app.launchEnvironment["LOBBY_REVIEW"] = "1"
    // a fresh pitch each run, so the review's bots are seated once
    let abc = Array("23456789bcdfghjkmnpqrstvwxz")
    app.launchEnvironment["PITCH_CODE"] = "k7m2q4rs" + String((0..<4).map { _ in abc.randomElement()! })
    for (k, v) in env { app.launchEnvironment[k] = v }
    app.launch()
    return app
  }

  private func save(_ name: String) {
    guard let dir = ProcessInfo.processInfo.environment["TW_SHOTS_DIR"], !dir.isEmpty else { return }
    let device = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? "device"
    let file = "\(dir)/\(device.replacingOccurrences(of: " ", with: "-"))-\(name).png"
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: file))
  }

  private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }

  /// A lobby row by the name it starts with (its label adds guest, host).
  private func named(_ app: XCUIApplication, _ name: String) -> XCUIElement {
    app.buttons.matching(NSPredicate(format: "identifier == 'player-name' AND label BEGINSWITH %@", name)).firstMatch
  }

  /// Wait until `ok` holds, a little at a time.
  private func eventually(_ seconds: Double = 15, _ ok: () -> Bool) -> Bool {
    let end = Date().addingTimeInterval(seconds)
    while Date() < end {
      if ok() { return true }
      RunLoop.current.run(until: Date().addingTimeInterval(0.3))
    }
    return ok()
  }

  func testTheLobbyAsDrawn() throws {
    let app = try launch()
    XCTAssertTrue(any(app, "lobby-pitch-name").waitForExistence(timeout: 20), "the lobby opens")
    XCTAssertTrue(any(app, "lobby-pitch-tag").exists, "the tag under the name")
    XCTAssertTrue(app.buttons["lobby-share"].exists, "SHARE in the head")
    XCTAssertTrue(any(app, "lobby-opt-throw").exists, "the throw on the You row")
    XCTAssertTrue(eventually { app.buttons.matching(identifier: "seat-level").count == 3 }, "three bots, each with Level")
    save("lobby")
    app.swipeUp()
    XCTAssertTrue(any(app, "lobby-game-line").waitForExistence(timeout: 5), "This game's line")
    XCTAssertTrue(app.buttons["lobby-options-open"].exists, "the host's OPTIONS")
    XCTAssertTrue(app.buttons["watchers"].isEnabled, "Watching opens its list")
    save("lobby-foot")
  }

  /// A guest's name changes only in Settings: SETTINGS stands beside it on the You row.
  func testAGuestReachesSettings() throws {
    let app = try launch(["REVIEW_ACCOUNT": ""])
    XCTAssertTrue(any(app, "lobby-pitch-name").waitForExistence(timeout: 20), "the lobby opens")
    let settings = app.buttons["you-settings"]
    XCTAssertTrue(settings.exists, "a guest's SETTINGS beside their name")
    save("lobby-guest")
    settings.tap()
    XCTAssertTrue(any(app, "settings-name-row").waitForExistence(timeout: 5), "Settings opens with the guest's name")
  }

  func testEachSheetOpens() throws {
    let app = try launch()
    XCTAssertTrue(any(app, "lobby-pitch-name").waitForExistence(timeout: 20))
    // a player with a card: facts, badges, VIEW PROFILE, and the host's band
    let kai = named(app, "Kai Halvorsen")
    XCTAssertTrue(kai.waitForExistence(timeout: 10))
    kai.tap()
    XCTAssertTrue(app.buttons["player-view"].waitForExistence(timeout: 5), "VIEW PROFILE")
    XCTAssertTrue(app.buttons["player-move"].exists && app.buttons["member-kick"].exists, "the host's band")
    save("sheet-player")
    app.buttons["player-sheet-close"].firstMatch.tap()
    // a guest: no profile, MUTE HOLLERS and the band
    let guest = named(app, "Lucky Birch")
    XCTAssertTrue(guest.waitForExistence(timeout: 5))
    guest.tap()
    XCTAssertTrue(app.buttons["player-mute"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["player-view"].exists, "a guest has no profile to view")
    save("sheet-guest")
    app.buttons["player-sheet-close"].firstMatch.tap()
    // a bot: its level and REMOVE BOT
    XCTAssertTrue(eventually { app.buttons.matching(identifier: "seat-level").count == 3 })
    named(app, "Club Bot").tap()
    XCTAssertTrue(any(app, "bot-level").waitForExistence(timeout: 5), "the bot's level")
    XCTAssertTrue(app.buttons["seat-remove"].exists)
    save("sheet-bot")
    app.buttons["player-sheet-close"].firstMatch.tap()
    // the watchers, then the host's options
    app.swipeUp()
    app.buttons["watchers"].tap()
    XCTAssertTrue(eventually(5) { app.buttons.matching(identifier: "watcher-row").count == 3 }, "three watchers")
    save("sheet-watchers")
    app.buttons["watchers-sheet-close"].firstMatch.tap()
    let options = app.buttons["lobby-options-open"]
    XCTAssertTrue(options.waitForExistence(timeout: 5))
    options.tap()
    let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'lobby-opt-'"))
    XCTAssertTrue(eventually(5) { rows.count >= 3 }, "the host's options, open")
    save("sheet-options")
  }
}
