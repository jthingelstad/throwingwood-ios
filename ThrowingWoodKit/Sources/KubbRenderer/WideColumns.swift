import CoreGraphics
import Foundation

// The wide layouts (Throwing Wood 2.1.2, the Desktop and iPad boards; the web's item 13,
// `WIDE_QUERY` in its src/ui/wide.js): on a window at least 1100 by 600 the home, Play a
// bot, the lobby and Settings from home spread into columns. A window, never the device:
// an iPad in Split View or Slide Over, upright, or any phone keeps the one column exactly.
//
// Pure: the app sizes its cards from these numbers and the tests check them.

public enum WideColumns {
  /// The web's `(min-width: 1100px) and (min-height: 600px)`, in points of the whole window
  /// (safe area included, as the web's viewport).
  public static let minWidth: CGFloat = 1100
  public static let minHeight: CGFloat = 600

  public static func on(_ size: CGSize) -> Bool {
    size.width >= minWidth && size.height >= minHeight
  }

  /// A card in columns is at most this wide, its face included (the web's
  /// `width: min(1120px, 100%)`); the home's bar and foot `homeWidth` (min(1180px, 100%)).
  public static let cardWidth: CGFloat = 1120
  public static let homeWidth: CGFloat = 1180
  /// The side column's rule: 24 pt in from its 2 pt hairline (the web's padding-left and
  /// border-left).
  public static let sideInset: CGFloat = 24

  /// How a card's two columns share its width (the web's grid-template-columns).
  public enum Split: Equatable, Sendable {
    /// The lobby: the main column the rest, the side minmax(300, 380); 32 apart.
    case lobby
    /// Play a bot: the tiles 1.4 fr, the options minmax(320, 1 fr); 28 apart.
    case solo
    /// Settings as the profile page: the device's rows 1 fr, the account 1.2 fr; 32 apart.
    case settings
    /// The home's foot: the menu minmax(360, 440), Play online the rest (its gap is the
    /// home's 12).
    case home

    public var gap: CGFloat {
      switch self {
      case .lobby, .settings: 32
      case .solo: 28
      case .home: 12
      }
    }
  }

  /// The two columns' widths across `inner`, the room inside a card's padding.
  public static func columns(inner: CGFloat, split: Split) -> (main: CGFloat, side: CGFloat) {
    let room = max(0, inner - split.gap)
    let side: CGFloat
    switch split {
    case .lobby: side = min(380, max(300, room * 0.4))
    case .solo: side = max(320, room / 2.4)
    case .settings: side = room * 1.2 / 2.2
    case .home:
      // the menu's column (minmax(360, 440)) and Play online the rest
      let main = min(room, min(440, max(360, room / 2)))
      return (main, max(0, room - main))
    }
    return (max(0, room - side), min(side, room))
  }

  /// A card's whole width in a window of `size` with insets `safe`: the cap, less the
  /// cards' 16 pt a side inside the safe area.
  public static func cardWidth(size: CGSize, safe: ScreenInsets, cap: CGFloat = cardWidth, side: CGFloat = 16)
    -> CGFloat
  {
    max(0, min(cap, size.width - safe.left - safe.right - 2 * side))
  }
}
