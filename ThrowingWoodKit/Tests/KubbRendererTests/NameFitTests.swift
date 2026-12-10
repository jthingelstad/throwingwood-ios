import CoreText
import Foundation
import KubbEngine
import KubbPitch
import Testing

@testable import KubbRenderer

/// Every name the engine can make (`names.all`: 4,133 player and 6,530 team names on
/// 0.13.3) fits every place the app draws one, measured in the app's own fonts (the
/// engine's docs/SESSION.md "Names", "Layout": the longest in characters is not the
/// widest). The web measures its own (its tests/game/names-fit-client.test.mjs).
///
/// The widths are the iPhone 16e's (375 pt wide, the smallest review phone), at the
/// default text size, on the 1.0 design's cards: a card is the screen less 16 a side and
/// 20 inside, 303 pt, and the name row is the name and CHANGE on one line. A name too
/// wide for its room shrinks (never truncates) down to its view's least scale; at the
/// largest text sizes CHANGE goes under the name and the name wraps between words.
@MainActor struct NameFitTests {
  /// A card's room on a 16e: 375 less 16 a side and 20 inside.
  static let card: CGFloat = 303
  /// CHANGE (Londrina Solid at 20, 14 and 4 in a side, its 3 pt shadow) and the gap to it.
  static func change(_ t: NameFitTests) -> CGFloat { t.width("CHANGE", Self.display, 20) + 2 * 18 + 3 + 10 }
  /// The name row's least scale (NameRowView) and the header's (the rail).
  static let rowScale: CGFloat = 0.6
  static let headerScale: CGFloat = 0.6
  /// The header's name beside its two numbers (about 88 pt) and MENU (about 66), its
  /// plate's insets and gaps (38): upright on a 16e (375 less 12 a side) and on its side
  /// (WideLayout.railSize, 300).
  static let headerUpright: CGFloat = 351 - 88 - 66 - 38
  static let headerWide: CGFloat = 300 - 88 - 66 - 38
  /// A word button in the picker (NamePickerView, two side by side, 10 apart), less its
  /// 10 a side and the chevron with its gap (17); its least scale is 0.6.
  static let word: CGFloat = (303 - 10) / 2 - 20 - 17
  static let wordScale: CGFloat = 0.6
  /// One of the four names to take (two to a row, 8 apart, 10 a side and the 2 pt
  /// border); its least scale is 0.7.
  static let suggestion: CGFloat = (303 - 8) / 2 - 20 - 4
  static let suggestionScale: CGFloat = 0.7
  /// The handoff card's name (Londrina Solid at 44, wrapping between words): the card's
  /// content on a 16e, 375 less 22 padding and 20 inset a side.
  static let handoffWord: CGFloat = 291

  static let display: CTFont = {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appending(path: "../../../ThrowingWood/Fonts/LondrinaSolid-Black.ttf").standardized
    let d = (CTFontManagerCreateFontDescriptorsFromData(try! Data(contentsOf: url) as CFData) as! [CTFontDescriptor])[0]
    return CTFontCreateWithFontDescriptor(d, 1, nil)
  }()

  func width(_ text: String, _ font: CTFont, _ size: CGFloat) -> CGFloat {
    let f = CTFontCreateCopyWithAttributes(font, size, nil, nil)
    let s = NSAttributedString(string: text, attributes: [kCTFontAttributeName as NSAttributedString.Key: f])
    return CTLineGetTypographicBounds(CTLineCreateWithAttributedString(s), nil, nil, nil)
  }
  /// The system face at a weight (SF, as SwiftUI's .headline and .body draw).
  func system(_ weight: CGFloat) -> CTFont {
    let base = CTFontCreateUIFontForLanguage(.system, 17, nil)!
    let traits = [kCTFontWeightTrait: weight] as CFDictionary
    let d = CTFontDescriptorCreateCopyWithAttributes(
      CTFontCopyFontDescriptor(base), [kCTFontTraitsAttribute: traits] as CFDictionary)
    return CTFontCreateWithFontDescriptor(d, 17, nil)
  }

  @Test func everyNameFitsEveryPlaceItIsDrawn() throws {
    let names = Names(engine: try Engine(appVersion: "test"))
    let players = try names.all(.player), teams = try names.all(.team)
    #expect(players.count > 4000 && teams.count > 6000)
    let bold = system(0.4)
    func widest(_ list: [String], _ font: CTFont, _ size: CGFloat) -> (String, CGFloat) {
      list.map { ($0, width($0, font, size)) }.max { $0.1 < $1.1 }!
    }
    let all = players + teams
    let words = Set(all.flatMap { $0.split(separator: " ").map(String.init) })
    let row = Self.card - Self.change(self)
    // the name rows: Settings at 30, the solo card at 26, the share card and the lobby's
    // You row at 24 (players), a side's team name at 22
    for (list, size) in [(players, CGFloat(30)), (players, 26), (players, 24), (teams, 22)] {
      let w = widest(list, Self.display, size)
      print("widest at \(size): \(w), room \(row), scale \(row / w.1)")
      #expect(w.1 * Self.rowScale <= row, "\(w) at \(size)")
    }
    // a side's team name in the lobby's half-width column (the two teams side by side,
    // 10 apart either side of the 2 pt hairline): CHANGE goes under the name there, so
    // the name has the column
    let column = (Self.card - 2 * 10 - 2) / 2
    let team = widest(teams, Self.display, 22)
    #expect(team.1 * Self.rowScale <= column, "\(team) in a column of \(column)")
    // a member's name in that column (Inter semibold 16, least scale 0.7), beside its
    // dot (about 10) and a card's king (20), 6 apart: TAKE OFF goes under the row there
    // and the name wraps between its words, so every word fits whole
    let member = widest(Array(Set(players.flatMap { $0.split(separator: " ").map(String.init) })), system(0.3), 16)
    #expect(member.1 * 0.7 <= column - 10 - 20 - 2 * 6, "\(member) beside a member's dot and king")
    // the picker's word buttons and the names to take (Inter bold 15, measured here in
    // the system's bold, about as wide)
    let word = widest(Array(words), bold, 15)
    print("widest word \(word), room \(Self.word)")
    #expect(word.1 * Self.wordScale <= Self.word, "\(word)")
    let taken = widest(players, bold, 15)
    print("widest name to take \(taken), room \(Self.suggestion)")
    #expect(taken.1 * Self.suggestionScale <= Self.suggestion, "\(taken)")
    let handoff = widest(Array(words), Self.display, 44)
    #expect(handoff.1 <= Self.handoffWord, "\(handoff)")
    let upright = widest(all, Self.display, 24), wide = widest(all, Self.display, 22)
    print("header: upright \(upright) in \(Self.headerUpright), wide \(wide) in \(Self.headerWide)")
    #expect(upright.1 * Self.headerScale <= Self.headerUpright, "\(upright)")
    #expect(wide.1 * Self.headerScale <= Self.headerWide, "\(wide)")
  }
}

extension NameFitTests {
  /// A scene tile's name (SceneTiles: Londrina Solid at 16, capitals, two lines where it
  /// needs them) fits a third of a 16e's card whole word by word: (303 less two 8 pt gaps)
  /// over three, less its 1 pt sides. Inter at 14, the web's, would not hold TOURNAMENT.
  @Test func everySceneNameFitsItsTile() {
    let room = (Self.card - 16) / 3 - 2
    for e in SceneID.catalogue {
      for word in e.name.uppercased().split(separator: " ") {
        #expect(width(String(word), Self.display, 16) <= room, "\(word): \(width(String(word), Self.display, 16)) > \(room)")
      }
    }
  }
}
