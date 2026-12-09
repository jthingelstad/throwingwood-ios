import Foundation
import KubbPitch
import Observation

/// The name builder as reels (Throwing Wood 2.1; the web's src/ui/name-reels.js, its
/// docs/SYSTEM.md "Name reels"; kubb-engine docs/NAMES.md section 12 "Reels"), in Settings
/// in place of the word steppers. The name as it reads, then a reel per word, like a slot
/// machine: a team's "The" is text, not a reel. Tap a reel to spin that word alone; HOLD
/// keeps a word while the others spin. Words from: every word, or one theme's (Wood,
/// Weather, Animals, The pitch, Old kings). SPIN turns every reel not held; SURPRISE ME
/// makes a whole new name, of any shape, and lets go of every hold.
///
/// Every turn is the engine's `names.spin` from this device's own seed, so every name it
/// gives is one the engine's check takes. A name with a themed word never reaches a pitch
/// that may play on 1.13 (`PitchController.wireName`). The words VoiceOver reads are here,
/// so they are tested.
@MainActor @Observable public final class NameReelsModel {
  public let kind: NameKind
  /// The builder's name for VoiceOver: "Your name".
  public let label: String
  public private(set) var text: String
  public private(set) var parts: NameParts
  /// The shape's literal ("The", `slot` nil) and a reel per slot, as the engine has them.
  public private(set) var reels: [Names.Reel]
  /// The slots held: a spin leaves them as they are.
  public private(set) var held: Set<Int> = []
  /// The theme the open reels draw from, nil for every word.
  public private(set) var theme: String?
  /// The slots the last turn changed (drawn as a turn; none after `set`).
  public private(set) var spun: [Int] = []
  /// Counts every turn, so a view can play the turn once.
  public private(set) var turns = 0
  /// What VoiceOver announces after a turn: "Your name: Foggy Puffin".
  public private(set) var announcement: String?
  /// Called with the new name after a turn (never after `set`).
  public var onChange: ((String) -> Void)?
  public let themes: [Names.Theme]
  @ObservationIgnored private let names: Names

  /// Whether this engine has the reels (2.1.0 on): the builder to show in place of the
  /// steppers.
  public static func available(_ names: Names) -> Bool { !names.themes().isEmpty }

  public init(names: Names, kind: NameKind, text: String, label: String) {
    self.names = names
    self.kind = kind
    self.label = label
    themes = names.themes()
    let r = names.parts(kind, text) ?? names.spin(kind, surprise: true)
    self.text = r?.text ?? text
    parts = r?.parts ?? NameParts(shape: "adj", words: [])
    reels = r?.reels ?? []
  }

  // MARK: - Words (the web's REEL_TEXT)

  public static let spinWord = "SPIN"
  public static let surpriseWord = "SURPRISE ME"
  public static let holdWord = "HOLD"
  public static let heldWord = "HELD"
  public static let fromWord = "Words from"
  public static let everyWord = "Every word"

  private func ordinal(_ slot: Int) -> String {
    let ordinals = ["first", "second", "third"]
    return slot < ordinals.count ? ordinals[slot] : "word \(slot + 1)"
  }
  /// A reel's group: "first word".
  public func reelGroupLabel(_ slot: Int) -> String { "\(ordinal(slot)) word" }
  /// A reel's button: "Spin the first word, Mossy".
  public func spinOneLabel(_ slot: Int, _ word: String) -> String { "Spin the \(ordinal(slot)) word, \(word)" }
  /// Its HOLD: "Hold Mossy" (pressed when held).
  public func holdLabel(_ word: String) -> String { "Hold \(word)" }
  /// SPIN: "Spin your name".
  public var spinAllLabel: String {
    "Spin " + (label.hasPrefix("Team ") ? label : label.prefix(1).lowercased() + label.dropFirst())
  }
  /// SPIN is off when every reel is held.
  public var canSpinAll: Bool { held.count < parts.words.count }

  // MARK: - Turns

  /// SPIN: every reel not held.
  public func spinAll() { turn(lock: held.sorted()) }
  /// A reel tapped: that word alone.
  public func spinOne(_ slot: Int) {
    guard parts.words.indices.contains(slot) else { return }
    turn(lock: parts.words.indices.filter { $0 != slot })
  }
  /// SURPRISE ME: a whole new name of any shape; every hold let go.
  public func surprise() { turn(lock: [], whole: true) }

  public func toggleHold(_ slot: Int) {
    guard parts.words.indices.contains(slot) else { return }
    if held.contains(slot) { held.remove(slot) } else { held.insert(slot) }
  }

  /// Words from: a theme's id, or nil for every word.
  public func pick(theme id: String?) {
    guard id == nil || themes.contains(where: { $0.id == id }) else { return }
    theme = id
  }

  /// One turn: a turn always changes something (a reel can land on the word it showed,
  /// so up to five draws, as the web's).
  private func turn(lock: [Int], whole: Bool = false) {
    if !whole, lock.count >= parts.words.count { return }
    var r: Names.Reels?
    for _ in 0..<5 {
      r = whole
        ? names.spin(kind, theme: theme, surprise: true)
        : names.spin(kind, parts: parts, lock: lock, theme: theme)
      if let r, r.text != text { break }
    }
    guard let r else { return }
    if whole { held = [] }
    parts = r.parts
    reels = r.reels
    spun = r.spun
    text = r.text
    turns += 1
    announcement = "\(label): \(r.text)"
    onChange?(r.text)
  }

  /// Another name shown (a change made elsewhere: SHUFFLE on a set-up card). Not
  /// announced, `onChange` is not called, and every hold is let go.
  public func set(_ t: String) {
    guard t != text, let r = names.parts(kind, t) else { return }
    text = r.text
    parts = r.parts
    reels = r.reels
    held = []
    spun = []
  }
}
