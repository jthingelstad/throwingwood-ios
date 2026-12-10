import XCTest

/// The remote's focus moved to `target` the way a person would: up, down, left or right
/// from whatever has the focus now, toward the target, until it has it.
@MainActor func focus(_ app: XCUIApplication, on target: XCUIElement, tries: Int = 40) -> Bool {
  for _ in 0..<tries {
    if target.hasFocus { return true }
    let now = app.buttons.matching(NSPredicate(format: "hasFocus == true")).firstMatch
    guard now.exists, target.exists else {
      XCUIRemote.shared.press(.down)
      continue
    }
    let a = now.frame, b = target.frame
    let dy = b.midY - a.midY, dx = b.midX - a.midX
    if abs(dy) > max(a.height, b.height) / 2 {
      XCUIRemote.shared.press(dy > 0 ? .down : .up)
    } else {
      XCUIRemote.shared.press(dx > 0 ? .right : .left)
    }
  }
  return target.hasFocus
}

/// The lobby's computer seats on the TV, as buttons (the host's), on `side`'s card when
/// one is named.
@MainActor func seats(_ app: XCUIApplication) -> XCUIElementQuery {
  app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'seat-cpu:'"))
}

/// Waits until `test` holds, up to `seconds`.
@MainActor func eventually(_ seconds: Double = 20, _ test: () -> Bool) -> Bool {
  let end = Date().addingTimeInterval(seconds)
  while Date() < end {
    if test() { return true }
    RunLoop.current.run(until: Date().addingTimeInterval(0.2))
  }
  return test()
}

/// The computer players to add before START, from `TV_COMPUTERS` ("B,B", "A,B"): each a
/// focus move to that team's ADD COMPUTER and a press of SELECT.
@MainActor func addComputers(_ app: XCUIApplication, _ sides: [String], file: StaticString = #filePath, line: UInt = #line) {
  for side in sides {
    let before = seats(app).count
    let add = app.buttons["add-computer-\(side)"].firstMatch
    XCTAssertTrue(add.waitForExistence(timeout: 20), file: file, line: line)
    XCTAssertTrue(focus(app, on: add), "ADD COMPUTER on Team \(side) takes the focus", file: file, line: line)
    XCUIRemote.shared.press(.select)
    XCTAssertTrue(eventually { seats(app).count == before + 1 }, "a computer seat on Team \(side)", file: file, line: line)
  }
}

/// Scene first (2.1.2): START A PITCH HERE, PLAY A BOT and PRACTICE open the scene picker,
/// its last scene focused; SELECT on that tile goes on with it.
@MainActor func takeTheFocusedScene(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
  XCTAssertTrue(app.buttons["scene-go"].firstMatch.waitForExistence(timeout: 20), "the scene picker", file: file, line: line)
  XCUIRemote.shared.press(.select)
}
