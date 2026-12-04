import KubbRenderer
import SwiftUI

/// The timed throw's heads-up display in the headset (the owner, 2026-12-04: "a more
/// comprehensive HUD in the headset"; the iPhone's was tiny there). One light,
/// see-through plate that stands beside the wood, turned to the eyes, layered in depth:
/// the iPhone's light bar (`ThrowHud.draw`, the same `DialState` through
/// `DialState.timed`) drawn large, the words of what to do now, the three steps with the
/// one to do lit, what is thrown and how far, and after a release a timing strip that
/// shows how early or late it was against the solid mark. While the throw waits it shows
/// quietly (the bands, the steps, the distance), and it is gone while nothing is the
/// player's to throw.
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
        ThrowDisplayView(shown: shown)
      } else {
        Color.clear.frame(width: 1, height: 1)
      }
    }
    .allowsHitTesting(false)
  }
}

/// The plate itself, for one moment.
struct ThrowDisplayView: View {
  let shown: ThrowDisplay

  /// The bar drawn this much larger than the phone's.
  static let barScale: CGFloat = 1.7
  static let width: CGFloat = 820

  var body: some View {
    let box = TimedHud.box
    let k = Self.barScale
    HStack(alignment: .top, spacing: 30) {
      Canvas { ctx, _ in
        ctx.scaleBy(x: k, y: k)
        ctx.withCGContext { cg in ThrowHud.draw(cg, TimedHud.bar, shown.dial, alpha: 1) }
      }
      .frame(width: box.width * k, height: box.height * k)
      // the bar floats a little in front of the plate, the words further still
      .offset(z: 14)

      VStack(alignment: .leading, spacing: 22) {
        header
        Text(shown.prompt ?? (shown.idle ? "READY" : " "))
          .font(.system(size: shown.idle ? 40 : 54, weight: .heavy, design: .rounded))
          .foregroundStyle(.white)
          .lineLimit(2)
          .minimumScaleFactor(0.6)
          .shadow(color: .black.opacity(0.55), radius: 4, y: 2)
          .accessibilityIdentifier("hud-prompt")
        steps
        if let off = shown.off, let half = shown.halfBand {
          TimingStrip(off: off, half: half)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .offset(z: 24)
    }
    .padding(32)
    .frame(width: Self.width, alignment: .topLeading)
    .background {
      // light and see-through: a thin dark tint and a fine edge, never a solid card
      RoundedRectangle(cornerRadius: 34, style: .continuous)
        .fill(.black.opacity(0.26))
        .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(.white.opacity(0.28), lineWidth: 2))
    }
    .opacity(shown.alpha)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spoken)
    .accessibilityIdentifier("timed-hud")
  }

  private var header: some View {
    HStack(spacing: 14) {
      Text(shown.wood)
        .font(.system(size: 26, weight: .heavy, design: .rounded))
        .foregroundStyle(.black)
        .padding(.horizontal, 14).padding(.vertical, 6)
        .background(.white.opacity(0.9), in: .capsule)
      if let d = shown.distance {
        Text(d)
          .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
          .foregroundStyle(.white.opacity(0.92))
      }
    }
  }

  /// The three steps, the one to do now lit, the ones done ticked.
  private var steps: some View {
    VStack(alignment: .leading, spacing: 10) {
      ForEach(Array(shown.steps.enumerated()), id: \.offset) { i, name in
        let n = i + 1
        let now = n == shown.step
        let done = shown.step > n || (shown.step == 0 && shown.off != nil)
        HStack(spacing: 14) {
          ZStack {
            Circle().fill(now ? Color.white : Color.white.opacity(done ? 0.35 : 0.12))
            if done {
              Image(systemName: "checkmark").font(.system(size: 20, weight: .heavy)).foregroundStyle(.black)
            } else {
              Text("\(n)").font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(now ? .black : .white)
            }
          }
          .frame(width: 40, height: 40)
          Text(name)
            .font(.system(size: 28, weight: now ? .heavy : .semibold, design: .rounded))
            .foregroundStyle(.white.opacity(now ? 1 : 0.6))
        }
        .offset(z: now ? 10 : 0)
      }
    }
  }

  private var spoken: String {
    var parts = [shown.prompt, shown.wood.capitalized, shown.distance].compactMap { $0 }
    if shown.step > 0, shown.step <= shown.steps.count {
      parts.append("Step \(shown.step) of 3, \(shown.steps[shown.step - 1].lowercased())")
    }
    return parts.joined(separator: ", ")
  }
}

/// After a release: the solid mark's width round the middle, and a tick where the release
/// came, early to the left and late to the right.
struct TimingStrip: View {
  let off: Double
  let half: Double

  var body: some View {
    let range = max(120, half * 3)
    let w: CGFloat = 520, h: CGFloat = 54
    let x = { (ms: Double) in CGFloat((max(-range, min(range, ms)) + range) / (2 * range)) * w }
    VStack(alignment: .leading, spacing: 6) {
      ZStack(alignment: .topLeading) {
        Capsule().fill(.white.opacity(0.16)).frame(width: w, height: 12).offset(y: (h - 12) / 2)
        // the solid mark
        RoundedRectangle(cornerRadius: 4)
          .fill(Color(red: 1, green: 0.78, blue: 0.2))
          .frame(width: max(6, x(half) - x(-half)), height: 26)
          .offset(x: x(-half), y: (h - 26) / 2)
        Rectangle().fill(.black.opacity(0.6)).frame(width: 2, height: 26).offset(x: x(0) - 1, y: (h - 26) / 2)
        // the release
        Capsule().fill(.white)
          .frame(width: 8, height: h)
          .shadow(color: .black.opacity(0.5), radius: 3)
          .offset(x: x(off) - 4)
          .offset(z: 8)
      }
      .frame(width: w, height: h, alignment: .topLeading)
      HStack {
        Text("EARLY")
        Spacer()
        Text("LATE")
      }
      .font(.system(size: 20, weight: .bold, design: .rounded))
      .foregroundStyle(.white.opacity(0.7))
      .frame(width: w)
    }
    .accessibilityHidden(true)
  }
}
