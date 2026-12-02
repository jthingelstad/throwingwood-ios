import XCTest

final class StartTests: XCTestCase {
  /// The start screen offers its two things, read from a couch.
  @MainActor func testStartScreen() {
    let app = XCUIApplication()
    app.launch()
    XCTAssertTrue(app.buttons["Start a pitch for this TV"].waitForExistence(timeout: 20))
    XCTAssertTrue(app.buttons["Watch an open game"].exists)
  }
}
