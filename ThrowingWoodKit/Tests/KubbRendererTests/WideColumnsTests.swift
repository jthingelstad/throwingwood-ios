import CoreGraphics
import Foundation
import Testing

@testable import KubbRenderer

/// The wide layouts (WideColumns.swift, 2.1.2's item 13): which windows spread the home,
/// Play a bot, the lobby and Settings into columns, and how the columns share a card.
@MainActor struct WideColumnsTests {
  /// The review iPads full screen, and the windows iPadOS 26 gives an app beside another.
  static let iPads: [(name: String, size: CGSize, columns: Bool)] = [
    ("iPad mini on its side", CGSize(width: 1133, height: 744), true),
    ("iPad mini upright", CGSize(width: 744, height: 1133), false),
    ("iPad Pro 11-inch on its side", CGSize(width: 1210, height: 834), true),
    ("iPad Pro 11-inch upright", CGSize(width: 834, height: 1210), false),
    ("iPad Pro 13-inch on its side", CGSize(width: 1376, height: 1032), true),
    ("iPad Pro 13-inch upright", CGSize(width: 1032, height: 1376), false),
    ("iPad Pro 13-inch, half of the screen on its side", CGSize(width: 684, height: 1032), false),
    ("iPad Pro 13-inch, two thirds on its side", CGSize(width: 940, height: 1032), false),
    ("iPad Pro 13-inch, a window as short as the web's least", CGSize(width: 1200, height: 600), true),
    ("a window just under the web's width", CGSize(width: 1099, height: 900), false),
    ("a window just under the web's height", CGSize(width: 1300, height: 599), false),
    ("Slide Over", CGSize(width: 375, height: 1032), false),
  ]

  @Test func theWebsSizeInPointsOfTheWindow() {
    for w in Self.iPads {
      #expect(WideColumns.on(w.size) == w.columns, "\(w.name)")
    }
  }

  /// No phone ever gets the columns, held either way: its layouts do not change.
  @Test func noPhoneSpreads() {
    for p in WideLayoutTests.iPhones + WideLayoutTests.phones {
      #expect(!WideColumns.on(p.size), "\(p.name) on its side")
      #expect(!WideColumns.on(CGSize(width: p.size.height, height: p.size.width)), "\(p.name) upright")
    }
  }

  /// The card is the web's 1120 at most, 16 inside the safe area on each side.
  @Test func theCardsWidth() {
    #expect(WideColumns.cardWidth(size: CGSize(width: 1376, height: 1032), safe: ScreenInsets(top: 24, bottom: 20)) == 1120)
    #expect(WideColumns.cardWidth(size: CGSize(width: 1133, height: 744), safe: ScreenInsets(top: 24, bottom: 20)) == 1101)
    #expect(
      WideColumns.cardWidth(
        size: CGSize(width: 1376, height: 1032), safe: ScreenInsets(), cap: WideColumns.homeWidth, side: 14) == 1180)
  }

  /// Each card's split, as the web's grid tracks, on the smallest and the largest window.
  @Test func theSplits() {
    for inner in [1061.0, 1080.0] as [CGFloat] {
      let lobby = WideColumns.columns(inner: inner, split: .lobby)
      #expect(lobby.side == 380)
      #expect(lobby.main + lobby.side + WideColumns.Split.lobby.gap == inner)
      let solo = WideColumns.columns(inner: inner, split: .solo)
      #expect(solo.side >= 320)
      #expect(abs(solo.main / solo.side - 1.4) < 0.001)
      let settings = WideColumns.columns(inner: inner, split: .settings)
      #expect(abs(settings.side / settings.main - 1.2) < 0.001)
      let home = WideColumns.columns(inner: inner, split: .home)
      #expect(home.main == 440)
      #expect(home.main + home.side + WideColumns.Split.home.gap == inner)
    }
    // never a negative column, however narrow
    for split in [WideColumns.Split.lobby, .solo, .settings, .home] {
      let c = WideColumns.columns(inner: 200, split: split)
      #expect(c.main >= 0 && c.side >= 0)
      #expect(c.main + c.side <= 200)
    }
  }
}
