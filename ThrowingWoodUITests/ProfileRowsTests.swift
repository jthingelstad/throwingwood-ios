import XCTest

/// The profile's BADGES row and PITCHES YOU PLAY ON MOST (3.0): signed in, with badges and
/// pitches on, both show under the card. 3.0.0 build 696 showed only EDIT PROFILE: each
/// row's load hung on a Group that drew nothing until the load was in, so it never ran.
/// The review stand-ins answer the loads (REVIEW_ACCOUNT, BADGES_REVIEW,
/// PITCH_CARD_REVIEW) and every service points at port 1, so nothing leaves the simulator.
@MainActor final class ProfileRowsTests: XCTestCase {
  func testTheProfileShowsItsBadgesAndPitches() {
    let app = XCUIApplication()
    app.launchEnvironment["SOCIAL"] = "accounts,badges,pitches"
    app.launchEnvironment["REVIEW_ACCOUNT"] = "Pine Otter"
    app.launchEnvironment["BADGES_REVIEW"] = "1"
    app.launchEnvironment["PITCH_CARD_REVIEW"] = "list"
    for service in ["PITCH_DEV_PORT", "API_DEV_PORT", "REELS_DEV_PORT"] {
      app.launchEnvironment[service] = "1"
    }
    app.launch()
    let chip = app.buttons["home-account"]
    XCTAssertTrue(chip.waitForExistence(timeout: 15), "the signed-in chip shows on home")
    chip.tap()
    XCTAssertTrue(app.descendants(matching: .any)["account-card"].waitForExistence(timeout: 5), "the profile opens")
    XCTAssertTrue(app.buttons["badges-all"].waitForExistence(timeout: 5), "the BADGES row shows ALL BADGES")
    XCTAssertTrue(app.descendants(matching: .any)["account-levels"].exists, "the BADGES row says its levels")
    XCTAssertTrue(app.descendants(matching: .any)["account-pitches"].exists, "the pitches played on most show")
    // the profile holds Settings (Jamie, 2026-12-10): its heading under the account's rows
    XCTAssertTrue(app.staticTexts["settings-title"].label == "Your profile", "signed in, the card is the profile")
    let heading = app.descendants(matching: .any)["settings-heading"]
    for _ in 0..<6 where !heading.isHittable { app.swipeUp() }
    XCTAssertTrue(heading.exists, "Settings is a section of the profile")
    // SIGN OUT EVERYWHERE asks first; STAY SIGNED IN goes back to the profile
    let all = app.buttons["account-signout-all"]
    for _ in 0..<6 where !all.isHittable { app.swipeDown() }
    XCTAssertTrue(all.isHittable, "SIGN OUT EVERYWHERE is on the profile")
    all.tap()
    XCTAssertTrue(app.buttons["signout-all-no"].waitForExistence(timeout: 5), "it asks first")
    app.buttons["signout-all-no"].tap()
    XCTAssertTrue(app.staticTexts["settings-title"].waitForExistence(timeout: 5), "STAY SIGNED IN keeps the profile")
  }
}
