import Foundation
import Testing

@testable import KubbRenderer

struct PitchsideScoreFileTests {
  private func sheet(done: Bool = true, rules: String = "Standard", turn: String? = "1. -",
                     position: String = "  |0,2 0,3|", name: String = "2026-Café.txt") throws -> ScoreSheet {
    var shown = ["[Rules \"\(rules)\"]", "[Team A \"Café\"]", ""]
    if let turn { shown.append(turn) }
    let object: [String: Any] = [
      "done": done, "name": name, "shown": shown, "text": (shown + [position, ""]).joined(separator: "\n")
    ]
    return try JSONDecoder().decode(ScoreSheet.self, from: JSONSerialization.data(withJSONObject: object))
  }

  @Test func sharesTheCompleteUTF8File() throws {
    let score = try sheet()
    var copy: PitchsideScoreFile? = try PitchsideScoreFile(sheet: score)
    let url = try #require(copy?.url)
    #expect(url.lastPathComponent == "2026-Café.pkn")
    #expect(try Data(contentsOf: url) == Data(score.text.utf8))
    let second = try PitchsideScoreFile(sheet: score)
    #expect(second.url != url)
    copy = nil
    #expect(!FileManager.default.fileExists(atPath: url.deletingLastPathComponent().path))
    #expect(FileManager.default.fileExists(atPath: second.url.path))
  }

  @MainActor @Test func finishedMatchUsesTheExistingSaveText() throws {
    let app = try PitchSession(appVersion: "test")
    let fixture = try #require(Bundle.module.url(forResource: "over", withExtension: "json", subdirectory: "Fixtures/solo"))
    try app.restore(String(contentsOf: fixture, encoding: .utf8), save: nil)
    let score = try app.sheet()
    let file = try PitchsideScoreFile(sheet: score)
    #expect(file.url.deletingPathExtension().lastPathComponent + ".txt" == score.name)
    #expect(try Data(contentsOf: file.url) == Data(score.text.utf8))
  }

  @Test func offersSheetsThatPitchsideReads() throws {
    #expect(try sheet().canShareWithPitchside)
    #expect(try !sheet(done: false).canShareWithPitchside)
    #expect(try !sheet(rules: "Kid rules, 2-4-6").canShareWithPitchside)
    #expect(try !sheet(turn: nil).canShareWithPitchside)
    #expect(try sheet(position: String(repeating: "é", count: 4096)).canShareWithPitchside)
    #expect(try !sheet(position: String(repeating: "é", count: 4097)).canShareWithPitchside)
    let large = String(repeating: String(repeating: "x", count: 4095) + "\n", count: 64)
    #expect(try !sheet(position: large).canShareWithPitchside)
  }
}
