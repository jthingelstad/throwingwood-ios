import CoreGraphics

@testable import KubbRenderer

/// The two layouts a screen can show (ThrowMeter.swift): the linear meter where it has its
/// room, else the clock. There is no player's choice any more; the layout tests ask for
/// each so the clock fallback's geometry stays covered on screens that would show the bar.
enum TestMeter: CaseIterable {
  case clock, linear
}

extension MeterLayout {
  static func make(
    kind: TestMeter, side: MeterSide, bounds: CGRect, safeTop: CGFloat, safeBottom: CGFloat,
    safeLeft: CGFloat = 0, safeRight: CGFloat = 0
  ) -> MeterLayout {
    switch kind {
    case .linear:
      make(side: side, bounds: bounds, safeTop: safeTop, safeBottom: safeBottom, safeLeft: safeLeft, safeRight: safeRight)
    case .clock:
      clock(side: side, bounds: bounds, safeTop: safeTop, safeBottom: safeBottom, safeLeft: safeLeft, safeRight: safeRight)
    }
  }
}
