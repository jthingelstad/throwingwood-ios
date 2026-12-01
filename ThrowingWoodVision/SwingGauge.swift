import KubbRenderer
import SwiftUI

/// The bands are the engine's target backswing and release, in degrees from six.
struct SwingGauge: View {
  let dial: DialState

  var body: some View {
    Canvas { context, size in
      func x(_ angle: Double) -> CGFloat { (max(-180, min(180, angle)) + 180) / 360 * size.width }
      func band(_ a: Double?, _ b: Double?, _ color: Color) {
        guard let a, let b else { return }
        let p = x(min(a,b))
        context.fill(Path(CGRect(x: p, y: 0, width: max(2, x(max(a,b))-p), height: size.height)), with: .color(color))
      }
      context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white.opacity(0.25)))
      band(dial.powerLo.map { -$0 }, dial.powerHi.map { -$0 }, .orange)
      band(dial.releaseLo, dial.releaseHi, .cyan)
      context.fill(Path(CGRect(x: x(dial.arm)-1, y: 0, width: 2, height: size.height)), with: .color(.white))
    }
    .frame(height: 5)
    .accessibilityHidden(true)
  }
}
