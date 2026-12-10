import Foundation
import KubbPitch
import Observation

/// The arriving card at a pitch with a PIN (2.1.2, the Pin board; the web's src/ui/pin.js
/// `pinGate`): the pitch's scene, "YOU'RE INVITED · PARK", its name, "<host>'s pitch has
/// a PIN. Ask them for it.", four boxes, JOIN, a number pad, JUST WATCH and CANCEL. It
/// stands over the screen from the pitch's first `pin` refusal until a join is taken.
/// The digits are kept here, in memory, while it stands; never stored.
@Observable @MainActor public final class PinGate {
  public enum Key: Equatable, Sendable { case digit(Int), delete }
  /// What the refusal said about the pitch (the first one's: a later `wrong` or `wait`
  /// carries the same).
  public let name: String?
  public let scene: String
  public let host: String?
  /// The digits typed so far, at most four.
  public private(set) var digits = ""
  /// The line under the boxes: wrong, or wait; nil before either.
  public private(set) var said: String?
  /// JOIN was pressed and the pitch has not answered yet.
  public private(set) var waiting = false
  /// `wait`: JOIN stays off until then.
  public private(set) var waitUntil: Date?
  private var waitTimer: Task<Void, Never>?
  /// Told the digits when JOIN is pressed (OnlinePitch: `PitchClient.joinWithPin`).
  var onJoin: ((String) -> Void)?

  public init(_ ask: PinAsk, now: Date = Date()) {
    name = ask.name
    scene = ask.scene.flatMap { SceneID.entry($0).id == $0 ? $0 : nil } ?? "day"
    host = ask.host
    self.ask(ask, now: now)
  }

  /// The scene's name for the kicker ("Park" for the day).
  public var sceneName: String { SceneID.entry(scene).name }
  public var kicker: String { PinWords.kicker(sceneName) }
  public var title: String { name ?? PinWords.title }
  public var has: String { PinWords.has(host) }
  /// JOIN can be pressed: four digits, no answer awaited, no wait to sit out.
  public func canJoin(now: Date = Date()) -> Bool {
    digits.count == 4 && !waiting && (waitUntil.map { now >= $0 } ?? true)
  }
  /// The boxes to VoiceOver: "PIN, four numbers", and how many are typed.
  public var spokenValue: String {
    digits.isEmpty ? "Empty" : digits.count == 1 ? "1 number typed" : "\(digits.count) numbers typed"
  }

  public func press(_ key: Key) {
    switch key {
    case .delete: if !digits.isEmpty { digits.removeLast() }
    case .digit(let d): if (0...9).contains(d), digits.count < 4 { digits += String(d) }
    }
    // JOIN stays off until the pitch answers the attempt it has (Codex on #229): a key
    // pressed meanwhile must not let the same PIN go twice and spend the tries
  }

  /// JOIN: the digits to the pitch, once, while it can be pressed.
  public func join(now: Date = Date()) {
    guard canJoin(now: now) else { return }
    waiting = true
    onJoin?(digits)
  }

  /// The pitch's answer to a join: needed (the first), wrong (the digits stay), or wait
  /// (JOIN off until the retry has passed).
  public func ask(_ ask: PinAsk, now: Date = Date()) {
    waiting = false
    switch ask.why {
    case .needed: break
    case .wrong: said = PinWords.wrong(host)
    case .wait:
      let ms = ask.retry ?? 600_000
      let until = now.addingTimeInterval(Double(ms) / 1000)
      waitUntil = until
      said = PinWords.wait(PinWords.waitMinutes(ask.retry))
      waitTimer?.cancel()
      waitTimer = Task { [weak self] in
        do { try await Task.sleep(for: .milliseconds(ms + 50)) } catch { return }
        // the wait is over: JOIN comes back with the digits typed
        if self?.waitUntil == until { self?.waitUntil = nil }
      }
    }
  }

  func close() {
    waitTimer?.cancel()
    onJoin = nil
  }
}
