import XCTest

/// Pick a pitch's head signed out (3.0 polish, web 3.0.8): SIGN IN sits beside the gear,
/// clear of the title at the default and the largest text sizes, and opens the sign-in
/// card; the gear pushes Settings, a page of the device's rows. Every service points at port 1, so nothing leaves the simulator.
/// `TEST_RUNNER_TW_SHOTS_DIR=<folder>` on the xcodebuild line also saves the pictures.
@MainActor final class HomeAccountChipTests: XCTestCase {
  private func home(accessibilitySize: Bool) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment["SOCIAL"] = "accounts"
    for service in ["PITCH_DEV_PORT", "API_DEV_PORT", "REELS_DEV_PORT"] {
      app.launchEnvironment[service] = "1"
    }
    let category = accessibilitySize ? "UICTContentSizeCategoryAccessibilityXXXL" : "UICTContentSizeCategoryL"
    app.launchArguments += ["-UIPreferredContentSizeCategoryName", category]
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

  private func checkMasthead(accessibilitySize: Bool, name: String) {
    let app = home(accessibilitySize: accessibilitySize)
    let chip = app.buttons["home-signin"]
    XCTAssertTrue(chip.waitForExistence(timeout: 15), "SIGN IN shows on home while signed out")
    let title = app.descendants(matching: .any)["pick-title"]
    let gear = app.buttons["Settings"]
    XCTAssertTrue(title.exists && gear.exists)
    XCTAssertFalse(chip.frame.intersects(title.frame), "the chip crowds the title: \(chip.frame) \(title.frame)")
    XCTAssertFalse(chip.frame.intersects(gear.frame))
    XCTAssertGreaterThanOrEqual(chip.frame.height, 44)
    XCTAssertLessThanOrEqual(chip.frame.maxX, app.windows.firstMatch.frame.maxX)
    save("home-\(name)")
    chip.tap()
    XCTAssertTrue(app.textFields["signin-email"].waitForExistence(timeout: 5), "the sign-in card opens")
    save("signin-\(name)")
  }

  func testTheGearPushesSettings() {
    let app = home(accessibilitySize: false)
    let gear = app.buttons["home-settings"]
    XCTAssertTrue(gear.waitForExistence(timeout: 15))
    gear.tap()
    XCTAssertTrue(app.staticTexts["settings-title"].waitForExistence(timeout: 5), "Settings is pushed")
    XCTAssertFalse(app.buttons["account-signin"].exists, "the account is not on Settings")
    save("settings-page")
    app.navigationBars.buttons.firstMatch.tap()
    XCTAssertTrue(app.descendants(matching: .any)["pick-title"].waitForExistence(timeout: 5), "back to the list")
  }

  func testSignInSitsInTheMastheadAndOpensTheCard() {
    checkMasthead(accessibilitySize: false, name: "default")
  }

  func testSignInFitsAtTheLargestText() {
    checkMasthead(accessibilitySize: true, name: "xxxl")
  }
}
