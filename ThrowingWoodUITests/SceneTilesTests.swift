import XCTest

@MainActor final class SceneTilesTests: XCTestCase {
  private func options(accessibilitySize: Bool = false) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment["MATCH_REVIEW"] = "options"
    app.launchEnvironment["REVIEW_SCENE"] = "day"
    for service in ["PITCH_DEV_PORT", "API_DEV_PORT", "REELS_DEV_PORT"] {
      app.launchEnvironment[service] = "1"
    }
    let category = accessibilitySize ? "UICTContentSizeCategoryAccessibilityXXXL" : "UICTContentSizeCategoryL"
    app.launchArguments += ["-UIPreferredContentSizeCategoryName", category]
    app.launch()
    return app
  }

  func testSceneButtonsAreGroupedAndAnnounceTheCurrentSelection() {
    let app = options()
    let scenes = app.descendants(matching: .any).matching(identifier: "Scene").firstMatch
    XCTAssertTrue(scenes.waitForExistence(timeout: 10))
    let park = scenes.buttons["Park"]
    let beach = scenes.buttons["Beach"]
    let camping = scenes.buttons["Camping"]
    XCTAssertEqual(park.value as? String, "selected, 1 of 9")
    XCTAssertTrue(park.isSelected)
    XCTAssertEqual(camping.value as? String, "3 of 9")
    XCTAssertEqual(park.frame.midY, beach.frame.midY, accuracy: 1)
    XCTAssertEqual(park.frame.midY, camping.frame.midY, accuracy: 1)
    XCTAssertGreaterThanOrEqual(park.frame.height, 48)
    beach.tap()
    XCTAssertTrue(beach.isSelected)
    XCTAssertEqual(beach.value as? String, "selected, 2 of 9")
    XCTAssertFalse(park.isSelected)
    XCTAssertEqual(park.value as? String, "1 of 9")
  }

  func testAccessibilityTextPlacesEachSceneOnItsOwnRow() {
    let app = options(accessibilitySize: true)
    let park = app.buttons["Park"]
    let beach = app.buttons["Beach"]
    XCTAssertTrue(park.waitForExistence(timeout: 10))
    XCTAssertEqual(park.frame.minX, beach.frame.minX, accuracy: 1)
    XCTAssertGreaterThanOrEqual(beach.frame.minY, park.frame.maxY)
    XCTAssertGreaterThanOrEqual(park.frame.height, 48)
  }
}
