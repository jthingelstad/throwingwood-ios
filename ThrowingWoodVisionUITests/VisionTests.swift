import XCTest

final class VisionTests: XCTestCase {
  @MainActor func testLaunches() throws {
    let app = XCUIApplication()
    app.launchEnvironment["VISION_TEST_SAVE"] = UUID().uuidString
    app.launch()
    XCTAssertTrue(app.buttons["play-computer"].waitForExistence(timeout: 20))
  }
}
