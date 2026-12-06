import UIKit

/// Display-board time restarts when a view joins a window and stops when it leaves.
@MainActor final class DisplayClock: NSObject {
  private let frame: (CFTimeInterval, CFTimeInterval) -> Void
  private var link: CADisplayLink?
  private var previous: CFTimeInterval?

  init(frame: @escaping (CFTimeInterval, CFTimeInterval) -> Void) {
    self.frame = frame
  }

  func setAttached(_ attached: Bool) {
    link?.invalidate()
    link = nil
    previous = nil
    guard attached else { return }
    let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
    link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
    link.add(to: .main, forMode: .common)
    self.link = link
  }

  @objc private func tick(_ link: CADisplayLink) {
    let now = link.timestamp
    let dt = min(0.1, previous.map { now - $0 } ?? 1.0 / 60)
    previous = now
    frame(now, dt)
  }
}
