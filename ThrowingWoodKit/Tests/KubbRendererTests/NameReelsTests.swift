import Foundation
import KubbEngine
import KubbPitch
import Testing

@testable import KubbRenderer

/// The name reels (NameReels.swift, the web's src/ui/name-reels.js): every turn is the
/// engine's `names.spin`, so every name is one the engine takes; a held word stays; SPIN
/// is off when every reel is held; SURPRISE ME lets go of every hold; the words VoiceOver
/// reads are the web's.
@MainActor struct NameReelsTests {
  func reels(_ text: String = "Mighty Maple") throws -> (NameReelsModel, Names) {
    let n = Names(engine: try Engine(appVersion: "test"))
    return (NameReelsModel(names: n, kind: .player, text: text, label: "Your name"), n)
  }

  @Test func theEngineHasTheReelsAndTheirThemes() throws {
    let (r, n) = try reels()
    #expect(NameReelsModel.available(n))
    #expect(r.themes.map(\.name) == ["Wood", "Weather", "Animals", "The pitch", "Old kings"])
    #expect(r.text == "Mighty Maple" && r.reels.map(\.word) == ["Mighty", "Maple"])
    #expect(r.reels.map(\.slot) == [0, 1])
  }

  @Test func aSpinChangesTheOpenWordsAndKeepsAHeldOne() throws {
    let (r, n) = try reels()
    var changes: [String] = []
    r.onChange = { changes.append($0) }
    r.toggleHold(0)
    for _ in 0..<20 {
      let before = r.text
      r.spinAll()
      #expect(r.parts.words[0] == "Mighty" && r.text != before)
      #expect(n.valid(.player, r.text).ok)
    }
    #expect(changes.count == 20 && r.announcement == "Your name: \(r.text)")
    r.toggleHold(1)
    #expect(!r.canSpinAll)
    let held = r.text
    r.spinAll()
    #expect(r.text == held)
  }

  @Test func tappingAReelSpinsThatWordAlone() throws {
    let (r, _) = try reels()
    for _ in 0..<10 {
      let before = r.parts.words
      r.spinOne(1)
      #expect(r.parts.words[0] == before[0] && r.parts.words[1] != before[1])
      #expect(r.spun == [1])
    }
  }

  @Test func aThemeDrawsItsWords() throws {
    let (r, _) = try reels()
    r.pick(theme: "weather")
    #expect(r.theme == "weather")
    // The engine's Weather adjectives (core/namewords.lua): its classic words and its new ones.
    let weatherWords = [
      "Breezy", "Frosty", "Stormy", "Sunny", "Windy", "Cloudy", "Dewy", "Foggy", "Gusty", "Hazy", "Rainy", "Snowy",
    ]
    var weather = 0
    for _ in 0..<10 {
      r.spinOne(0)
      if weatherWords.contains(r.parts.words[0]) { weather += 1 }
    }
    #expect(weather == 10)
    r.pick(theme: "not-a-theme")
    #expect(r.theme == "weather")
    r.pick(theme: nil)
    #expect(r.theme == nil)
  }

  @Test func surpriseMeLetsGoOfEveryHold() throws {
    let (r, n) = try reels()
    r.toggleHold(0)
    r.toggleHold(1)
    let before = r.text
    r.surprise()
    #expect(r.held.isEmpty && r.text != before && n.valid(.player, r.text).ok)
  }

  @Test func setShowsANameWithoutTellingAnyone() throws {
    let (r, _) = try reels()
    var told = false
    r.onChange = { _ in told = true }
    r.toggleHold(0)
    r.set("Lucky Larch")
    #expect(r.text == "Lucky Larch" && r.held.isEmpty && !told && r.announcement == nil)
    r.set("Ada")  // not a name: nothing changes
    #expect(r.text == "Lucky Larch")
  }

  @Test func theWordsAreTheWebs() throws {
    let (r, _) = try reels()
    #expect(r.spinOneLabel(0, "Mighty") == "Spin the first word, Mighty")
    #expect(r.holdLabel("Maple") == "Hold Maple")
    #expect(r.spinAllLabel == "Spin your name")
    #expect(r.reelGroupLabel(1) == "second word")
    #expect(
      [NameReelsModel.spinWord, NameReelsModel.surpriseWord, NameReelsModel.holdWord, NameReelsModel.heldWord,
       NameReelsModel.fromWord, NameReelsModel.everyWord]
        == ["SPIN", "SURPRISE ME", "HOLD", "HELD", "Words from", "Every word"])
  }
}
