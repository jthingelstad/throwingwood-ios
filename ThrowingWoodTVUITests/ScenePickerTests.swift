import XCTest

/// The lobby's SCENE (the owner, 2026-12-04): one button with the scene's picture, which
/// opens every scene as a picture; SELECT picks one and the lobby shows it; Menu closes the
/// picker with nothing changed. Needs the local pitch server of tools/tv-crossplay.mjs, as
/// LobbyComputersTests; off without it.
final class ScenePickerTests: XCTestCase {
  struct Peer: Decodable { let port: Int }

  @MainActor func testPickASceneFromItsPicture() async throws {
    let env = ProcessInfo.processInfo.environment
    guard let port = env["TV_BROWSER_PEER"].flatMap(UInt16.init) else {
      throw XCTSkip("Start tools/tv-crossplay.mjs for its local pitch server.")
    }
    let shots = env["TV_SHOTS"].map { URL(fileURLWithPath: $0) }
    func shot(_ name: String) {
      guard let shots else { return }
      try? FileManager.default.createDirectory(at: shots, withIntermediateDirectories: true)
      try? XCUIScreen.main.screenshot().pngRepresentation.write(to: shots.appending(path: name + ".png"))
    }
    let (data, _) = try await URLSession.shared.data(from: try XCTUnwrap(URL(string: "http://127.0.0.1:\(port)/state")))
    let peer = try JSONDecoder().decode(Peer.self, from: data)
    let app = XCUIApplication()
    app.launchEnvironment["PITCH_DEV_PORT"] = String(peer.port)
    app.launchEnvironment["API_DEV_PORT"] = String(peer.port)
    app.launch()
    XCTAssertTrue(app.buttons["display-host"].firstMatch.waitForExistence(timeout: 30))
    XCUIRemote.shared.press(.select)
    takeTheFocusedScene(app)
    let choose = app.buttons["scene-choose"].firstMatch
    XCTAssertTrue(choose.waitForExistence(timeout: 30))
    shot("lobby-scene")
    XCTAssertTrue(focus(app, on: choose))
    XCUIRemote.shared.press(.select)

    // every scene, as a picture, none of them over another
    let tiles = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'scene-' AND identifier != 'scene-choose' AND identifier != 'scene-go'"))
    XCTAssertTrue(eventually { tiles.count >= 9 }, "\(tiles.count) scenes")
    let frames = (0..<tiles.count).map { tiles.element(boundBy: $0).frame }
    for i in frames.indices {
      XCTAssertTrue(app.frame.contains(frames[i]), "scene \(i) on the screen")
      for j in frames.indices where j > i { XCTAssertFalse(frames[i].intersects(frames[j]), "scenes \(i) and \(j) apart") }
    }
    shot("scene-picker")

    // Menu: closed, nothing changed
    let before = choose.label
    XCUIRemote.shared.press(.menu)
    XCTAssertTrue(choose.waitForExistence(timeout: 10))
    XCTAssertEqual(choose.label, before)

    // pick Beach
    XCTAssertTrue(focus(app, on: choose))
    XCUIRemote.shared.press(.select)
    let beach = app.buttons["scene-beach"].firstMatch
    XCTAssertTrue(beach.waitForExistence(timeout: 10))
    XCTAssertTrue(focus(app, on: beach))
    shot("scene-picker-beach")
    XCUIRemote.shared.press(.select)
    XCTAssertTrue(eventually { choose.exists && choose.label == "Scene, Beach" }, choose.label)
    shot("lobby-beach")
  }
}
