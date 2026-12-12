import Foundation
import Testing
@testable import KubbRenderer

@Suite struct ThrowFlagTests {
  // Shared with the web's tests/engine/throw-flags.json.
  @Test func shownAndSpokenVerdicts() throws {
    struct Example: Decodable { let result: ThrowResult, flag: String? }
    let url = try #require(Bundle.module.url(forResource: "throw-flags", withExtension: "json", subdirectory: "Fixtures"))
    let examples = try JSONDecoder().decode([Example].self, from: Data(contentsOf: url))
    #expect(examples.count >= 15)
    for example in examples {
      let result = example.result
      #expect(result.headline == example.flag)
      if let flag = example.flag {
        let spoken = VerdictWords.spoken(flag: result.headline, words: result.words, rest: result.shownRest)
        #expect(spoken.lowercased().contains(flag.lowercased()))
      }
    }
  }
}
