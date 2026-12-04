import KubbRenderer
import SwiftUI

/// The timed throw's heads-up display in the headset: the iPhone's light marks
/// (`ThrowHud.draw`, the same `DialState` through `DialState.timed`) on a small panel that
/// floats beside the wood at life size and at the table's near edge. The rail runs up and
/// down as on the phone: the knob drops as the hand pulls back, sweeps up through the solid
/// mark as the arm swings. Drawn only while a pull, a swing or the last words are up.
struct TimedHud: View {
  let game: Game

  /// The bar's own box, in points: the linear meter's width and height (`LinearMeter.tune`).
  static let box = CGRect(x: 0, y: 0, width: LinearMeter.tune.widthMax, height: LinearMeter.tune.heightMax)
  static let bar = LinearMeter(box: box, side: .left)

  var body: some View {
    let _ = game.revision
    let live = game.timed != nil || game.timedLast != nil
    TimelineView(.animation(minimumInterval: nil, paused: !live)) { context in
      // the system clock the stroke is judged on, not the timeline's date
      let _ = context.date
      if let shown = game.hud(at: Game.now) {
        HStack(alignment: .center, spacing: 18) {
          Canvas { ctx, _ in
            ctx.withCGContext { cg in ThrowHud.draw(cg, Self.bar, shown.dial, alpha: CGFloat(shown.alpha)) }
          }
          .frame(width: Self.box.width, height: Self.box.height)
          VStack(alignment: .leading, spacing: 6) {
            ForEach(shown.words, id: \.self) { line in
              Text(line)
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.5), radius: 3, y: 1)
            }
          }
          .frame(width: 360, alignment: .leading)
          .opacity(shown.alpha)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(shown.words.joined(separator: ", "))
        .accessibilityIdentifier("timed-hud")
      } else {
        Color.clear.frame(width: 1, height: 1)
      }
    }
    .allowsHitTesting(false)
  }
}
