import KubbRenderer
import UIKit

/// The meters' colours: the web's HUD palette (src/render/palette.js), so the
/// linear meter is the same instrument on a phone and in a browser.
@MainActor enum MeterPaint {
  /// The last throw's marks: a faded ghost of the knob, about 60% of its size at
  /// about 45% opacity, where the knob was (the same on the web).
  static let ghostSize: CGFloat = 0.6
  static let ghostAlpha: CGFloat = 0.45
  static func hex(_ v: UInt32, _ a: CGFloat = 1) -> UIColor {
    UIColor(
      red: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
      blue: CGFloat(v & 0xff) / 255, alpha: a)
  }
  // the day's are the web's HUD as they always were; a scene's are its skin's
  private static func pick(_ day: @autoclosure () -> UIColor, _ scene: (SceneSkin) -> SkinPaint) -> UIColor {
    let s = SkinStore.shared.skin
    return s.isDay ? day() : UIColor(scene(s))
  }
  static var face: UIColor { pick(hex(0xfbf6ea), \.face) }
  static var faceShade: UIColor { pick(hex(0xeadfc8), \.faceShade) }
  static var ring: UIColor { pick(hex(0xf1e7d2), \.ring) }
  static var power: UIColor { pick(hex(0xff7a3d), \.power) }
  static var powerDeep: UIColor { pick(hex(0xc4521f), \.powerDeep) }
  static var release: UIColor { pick(hex(0x33b6e8), \.release) }
  static var releaseDeep: UIColor { pick(hex(0x1f7fa8), \.releaseDeep) }
  static var dead: UIColor { pick(hex(0xc9bfa9), \.dead) }
  static var over: UIColor { pick(hex(0xe5484d), \.over) }
  static var hand: UIColor { pick(hex(0x7a5530), \.hand) }
  static var knob: UIColor { pick(hex(0xf2e2c0), \.meterKnob) }
  static var knobGrab: UIColor { pick(UIColor.white, \.knobGrab) }
  static var glow: UIColor { pick(UIColor(red: 1, green: 246 / 255, blue: 200 / 255, alpha: 0.55), \.glow) }
}

/// The engine's prompts are the crank's; on the linear meter they read as its own motion.
func linearWords(_ prompt: String?) -> String? {
  switch prompt {
  case "WIND BACK": "DRAW BACK"
  case "FLICK!": "FLING!"
  case "CRANK DOWN": "BACK TO MIDDLE"
  default: prompt
  }
}

/// The engine's idle prompt as the timed throw reads it (the web trial's timedDial): its
/// WIND BACK is the clock's, so the meter says PULL, LET GO, TAP; the rest as each meter
/// words them.
func timedWords(_ prompt: String?, linear: Bool) -> String? {
  if prompt == "WIND BACK" { return TimedThrow.idlePrompt }
  return linear ? linearWords(prompt) : prompt
}

extension PracticeHUD {
  /// The linear meter (KubbRenderer `LinearMeter`): the same instrument as the
  /// clock laid out straight. A heavy ink frame with a hard shadow; the lane as
  /// the clock's ring (targets solid across it, ink edges); the channel as its
  /// face, with the hours ticked in. Down the channel runs the slot the knob
  /// slides in; the wooden stem fills it from home to the knob. Home is a hub in
  /// the groove, marked across the body and by an index in the lane, and the
  /// prompt is a tab hung off the body there. Each end is a stop.
  /// `distance`: the throw's distance ("8 m") on an inverted tab beside DRAW BACK.
  /// `watch`: the WATCH tab's colours in place of the prompt (another's turn).
  func linear(
    _ d: DialState, _ g: LinearMeter, held: Bool, prompt: String?, distance: String? = nil,
    watch: (fill: UIColor, type: UIColor)? = nil, tabOnly: Bool = false
  ) {
    if tabOnly {
      // the WATCH tab alone, over a meter drawn faded
      let laneFirst = g.side != .left
      tab(g, MeterWords.watch, lane: laneFirst ? (g.left + g.frame, g.divider) : (g.divider, g.right - g.frame), colours: watch)
      return
    }
    let ctx = context
    ctx.saveGState()
    defer { ctx.restoreGState() }
    ctx.setLineJoin(.round)
    ctx.setLineCap(.round)
    let R = LinearMeter.tune.range
    let lw = max(1, g.width * 0.024)
    let live = d.phase == "winding" || d.phase == "swinging"
    let in0 = g.left + g.frame, in1 = g.right - g.frame
    let top = g.top + g.frame, bottom = g.bottom - g.frame
    let laneFirst = g.side != .left  // the lane on the left, toward the centre
    let lane = laneFirst ? (in0, g.divider) : (g.divider, in1)
    let chan = laneFirst ? (g.divider, in1) : (in0, g.divider)
    let laneC = (lane.0 + lane.1) / 2
    let kc = g.knobX
    let slotW = max(4, g.channelWidth * 0.17)
    let corner = g.width * 0.12
    func y(_ a: Double) -> CGFloat { g.y(arm: a) }
    func band(_ span: (CGFloat, CGFloat), _ a0: Double, _ a1: Double) -> CGRect {
      let y0 = y(a0), y1 = y(a1)
      return CGRect(x: span.0, y: min(y0, y1), width: span.1 - span.0, height: abs(y1 - y0))
    }
    func fill(_ r: CGRect, _ c: UIColor) {
      ctx.setFillColor(c.cgColor)
      ctx.fill(r)
    }
    func across(_ a: Double, _ width: CGFloat) {
      line(CGPoint(x: in0, y: y(a)), CGPoint(x: in1, y: y(a)), ink, width)
    }

    // the body: hard shadow, ink frame
    let body = CGRect(x: g.left, y: g.top, width: g.width, height: g.bottom - g.top)
    ctx.setFillColor(ink.cgColor)
    ctx.addPath(
      CGPath(
        roundedRect: body.offsetBy(dx: g.shadow, dy: g.shadow), cornerWidth: corner,
        cornerHeight: corner, transform: nil))
    ctx.fillPath()
    ctx.addPath(CGPath(roundedRect: body, cornerWidth: corner, cornerHeight: corner, transform: nil))
    ctx.fillPath()
    ctx.saveGState()
    let innerCorner = max(1, corner - g.frame)
    let inner = CGRect(x: in0, y: top, width: in1 - in0, height: bottom - top)
    ctx.addPath(
      CGPath(roundedRect: inner, cornerWidth: innerCorner, cornerHeight: innerCorner, transform: nil))
    ctx.clip()

    // the face and the ring
    fill(CGRect(x: chan.0, y: top, width: chan.1 - chan.0, height: bottom - top), held ? MeterPaint.knobGrab : MeterPaint.face)
    fill(CGRect(x: lane.0, y: top, width: lane.1 - lane.0, height: bottom - top), MeterPaint.ring)

    // the zones: the dead zone dotted, past overpowered hatched
    if d.deadDeg > 0 {
      let r = band(chan, -d.deadDeg, 0)
      fill(r, MeterPaint.faceShade)
      ctx.saveGState()
      ctx.clip(to: r)
      ctx.setFillColor(MeterPaint.dead.cgColor)
      let step = max(3, g.channelWidth * 0.14)
      var row = 0
      var yy = r.minY + step / 2
      while yy < r.maxY + step {
        var x = chan.0 + (row % 2 == 1 ? step / 2 : 0)
        while x < chan.1 + step {
          ctx.fillEllipse(in: CGRect(x: x - step * 0.14, y: yy - step * 0.14, width: step * 0.28, height: step * 0.28))
          x += step
        }
        yy += step
        row += 1
      }
      ctx.restoreGState()
    }
    let over = overStart(d)
    if over < R {
      let r = band(chan, -R, -over)
      ctx.saveGState()
      ctx.clip(to: r)
      let step = max(3, g.channelWidth * 0.16)
      ctx.setStrokeColor(MeterPaint.over.cgColor)
      ctx.setLineWidth(step * 0.28)
      ctx.setLineCap(.butt)
      var dd = -r.height
      while dd < r.width + r.height {
        ctx.move(to: CGPoint(x: r.minX + dd, y: r.minY))
        ctx.addLine(to: CGPoint(x: r.minX + dd + r.height, y: r.maxY))
        dd += step
      }
      ctx.strokePath()
      ctx.restoreGState()
      fill(band(lane, -R, -over), MeterPaint.over)
      across(-over, lw)
    }
    // the targets: power behind home, striped; release ahead of it, solid; both with
    // ink end-marks (the 1.0 design: told apart by shape, never by colour alone)
    let mark = max(2, lw * 1.8)
    if let lo = d.powerLo, let hi = d.powerHi, hi > lo {
      let r = band((in0, in1), -hi, -lo)
      ctx.saveGState()
      ctx.clip(to: r)
      stripes(in: r, MeterPaint.power, step: max(5, g.channelWidth * 0.16))
      ctx.restoreGState()
      across(-hi, mark)
      across(-lo, mark)
    }
    if let lo = d.releaseLo, let hi = d.releaseHi, hi > lo {
      fill(band(chan, lo, hi), MeterPaint.release)
      fill(band(lane, lo, hi), MeterPaint.releaseDeep)
      across(lo, mark)
      across(hi, mark)
    }

    // the ends: past each stop the face is shaded, with a wooden peg in the lane
    for (y0, y1) in [(top, g.yForward), (g.yBack, bottom)] {
      fill(CGRect(x: in0, y: y0, width: in1 - in0, height: y1 - y0), MeterPaint.faceShade)
      let py = (y0 + y1) / 2 + (y0 == top ? g.frame * 0.25 : -g.frame * 0.25)
      let pr = min((lane.1 - lane.0) * 0.28, (y1 - y0) * 0.28)
      let peg = CGRect(x: laneC - pr, y: py - pr, width: 2 * pr, height: 2 * pr)
      ctx.setFillColor(MeterPaint.knob.cgColor)
      ctx.fillEllipse(in: peg)
      ctx.setStrokeColor(ink.cgColor)
      ctx.setLineWidth(lw)
      ctx.strokeEllipse(in: peg)
      disk(CGPoint(x: laneC, y: py), max(0.8, pr * 0.3), MeterPaint.hand)
    }
    across(R, lw * 1.6)
    across(-R, lw * 1.6)

    // the lane's edge and the hours: ticked in from the lane toward the slot,
    // the quarters longer
    line(CGPoint(x: g.divider, y: top), CGPoint(x: g.divider, y: bottom), ink, lw)
    let inward: CGFloat = kc > g.divider ? 1 : -1
    let rail = kc - inward * slotW / 2
    var a = -R + 30
    while a < R {
      if a != 0 {
        let long = Int(a) % 90 == 0
        line(
          CGPoint(x: g.divider, y: y(a)),
          CGPoint(x: g.divider + (rail - g.divider) * (long ? 0.78 : 0.5), y: y(a)), ink,
          long ? lw * 2 : lw)
      }
      a += 30
    }

    // the slot, stop to stop: an ink groove
    ctx.setFillColor(ink.cgColor)
    ctx.addPath(
      CGPath(
        roundedRect: CGRect(x: kc - slotW / 2, y: g.yForward - slotW / 2, width: slotW, height: g.yBack - g.yForward + slotW),
        cornerWidth: slotW / 2, cornerHeight: slotW / 2, transform: nil))
    ctx.fillPath()

    // home: the line a throw is flung through, the six's index in the lane, the hub
    across(0, lw * 2.4)
    let ix = (lane.1 - lane.0) * 0.42
    let iBase = g.divider - inward * ix
    ctx.setFillColor(ink.cgColor)
    ctx.move(to: CGPoint(x: g.divider, y: g.yHome))
    ctx.addLine(to: CGPoint(x: iBase, y: g.yHome - ix * 0.85))
    ctx.addLine(to: CGPoint(x: iBase, y: g.yHome + ix * 0.85))
    ctx.closePath()
    ctx.fillPath()
    disk(CGPoint(x: kc, y: g.yHome), slotW * 0.95, ink)

    // the arm: at rest the knob is home; held, it is where the finger has it
    let raw = live ? d.arm : (held ? d.crank : 0)
    let arm = max(-R, min(R, raw))
    let ky = y(arm)
    let kr = g.knobRadius * (held ? 1.08 : 1)
    if held {
      let cw = chan.1 - chan.0
      ctx.setFillColor(MeterPaint.glow.cgColor)
      ctx.addPath(
        CGPath(
          roundedRect: CGRect(x: chan.0, y: ky - kr * 1.7, width: cw, height: kr * 3.4),
          cornerWidth: cw * 0.5, cornerHeight: min(cw * 0.5, kr * 1.7), transform: nil))
      ctx.fillPath()
    }
    if abs(ky - g.yHome) > 1 {
      let stW = slotW - lw * 1.3
      ctx.setFillColor(MeterPaint.hand.cgColor)
      ctx.addPath(
        CGPath(
          roundedRect: CGRect(x: kc - stW / 2, y: min(ky, g.yHome) - stW / 2, width: stW, height: abs(ky - g.yHome) + stW),
          cornerWidth: stW / 2, cornerHeight: stW / 2, transform: nil))
      ctx.fillPath()
    }
    linearMarks(d, g, lane: lane, knob: (kc, kr), live: live, lw: lw)
    ctx.restoreGState()  // the body's clip

    // the knob: a little baton end, wood with an ink rim and end-grain rings
    woodKnob(CGPoint(x: kc, y: ky), kr, held: held, lw: lw)

    if let watch {
      tab(g, MeterWords.watch, lane: lane, colours: watch)
    } else if let prompt {
      let t = tab(g, prompt, lane: lane)
      if let distance, MeterWords.showsDistance(prompt) { distanceTab(g, distance, beside: t) }
    }
  }

  /// The throw's distance on an inverted tab beside the prompt's, toward the middle
  /// (within the tab's room, `LinearMeter.tab`).
  private func distanceTab(_ g: LinearMeter, _ text: String, beside t: CGRect) {
    let h = g.promptHeight
    let font = UIFont(name: "LondrinaSolid-Black", size: max(14, (h * 0.62).rounded())) ?? .boldSystemFont(ofSize: 14)
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: paper]
    let s = (text as NSString).size(withAttributes: attributes)
    let w = s.width + h * 0.6
    let x = g.tabDirection < 0 ? t.minX - 6 - w : t.maxX + 6
    let rect = CGRect(x: x, y: g.yHome - h / 2, width: w, height: h)
    let r = h * 0.22
    ink.setFill()
    UIBezierPath(roundedRect: rect.offsetBy(dx: g.shadow * 0.8, dy: g.shadow * 0.8), cornerRadius: r).fill()
    UIBezierPath(roundedRect: rect, cornerRadius: r).fill()
    (text as NSString).draw(
      in: CGRect(x: rect.midX - s.width / 2, y: g.yHome - s.height / 2 + h * 0.04, width: s.width, height: s.height),
      withAttributes: attributes)
  }

  /// A little baton end: the knob of both meters.
  func woodKnob(_ c: CGPoint, _ kr: CGFloat, held: Bool, lw: CGFloat) {
    disk(CGPoint(x: c.x + kr * 0.18, y: c.y + kr * 0.18), kr, ink)
    let r = CGRect(x: c.x - kr, y: c.y - kr, width: 2 * kr, height: 2 * kr)
    context.setFillColor((held ? MeterPaint.knobGrab : MeterPaint.knob).cgColor)
    context.fillEllipse(in: r)
    context.setStrokeColor(ink.cgColor)
    context.setLineWidth(lw * 1.8)
    context.strokeEllipse(in: r)
    context.setStrokeColor(MeterPaint.hand.cgColor)
    context.setLineWidth(lw * 0.8)
    for k in [0.62, 0.36] as [CGFloat] {
      context.strokeEllipse(in: r.insetBy(dx: kr * (1 - k), dy: kr * (1 - k)))
    }
    disk(c, kr * 0.14, MeterPaint.hand)
  }

  /// The prompt: a tab hung off the body on the lane's side at home, its inner
  /// end tucked under the frame so it is one piece with the body.
  @discardableResult private func tab(
    _ g: LinearMeter, _ text: String, lane: (CGFloat, CGFloat), colours: (fill: UIColor, type: UIColor)? = nil
  ) -> CGRect {
    let h = g.promptHeight
    let inverted = text.hasSuffix("!")
    let font = UIFont(name: "LondrinaSolid-Black", size: (h * 0.74).rounded()) ?? .boldSystemFont(ofSize: h * 0.74)
    let attributes: [NSAttributedString.Key: Any] = [
      .font: font, .foregroundColor: colours?.type ?? (inverted ? paper : ink),
    ]
    let size = (text as NSString).size(withAttributes: attributes)
    let w = size.width + h * 0.8
    let dir = g.tabDirection
    let out = dir < 0 ? g.left : g.right
    let x1 = out - dir * g.frame * 0.5
    let x0 = x1 + dir * (w + g.frame * 0.5)
    let left = min(x0, x1)
    let rect = CGRect(x: left, y: g.yHome - h / 2, width: abs(x1 - x0), height: h)
    let r = h * 0.22
    func path(_ rect: CGRect) -> UIBezierPath {
      UIBezierPath(
        roundedRect: rect, byRoundingCorners: dir < 0 ? [.topLeft, .bottomLeft] : [.topRight, .bottomRight],
        cornerRadii: CGSize(width: r, height: r))
    }
    let sh = g.shadow * 0.8
    ink.setFill()
    path(rect.offsetBy(dx: sh, dy: sh)).fill()
    let p = path(rect)
    (colours?.fill ?? (inverted ? ink : paper)).setFill()
    p.fill()
    ink.setStroke()
    p.lineWidth = max(1.5, h * 0.1)
    p.stroke()
    let cx = (x0 + x1) / 2 + dir * g.frame / 4
    (text as NSString).draw(
      in: CGRect(x: cx - size.width / 2, y: g.yHome - size.height / 2 + h * 0.05, width: size.width, height: size.height),
      withAttributes: attributes)
    return rect
  }

  /// Where the red begins: the engine's overpowered mark (11 o'clock), but never
  /// over the power target. The engine's own overpower cost starts past the
  /// target's top (core/throwplan `past = back - powerHi`), so a target that
  /// lies past 11 o'clock (a long throw) is not overpowered.
  func overStart(_ d: DialState) -> Double {
    max(d.overDeg, d.powerHi ?? 0)
  }

  /// A last-throw mark on either meter: the knob's own shape at `MeterPaint.ghostSize`
  /// of its size and `MeterPaint.ghostAlpha`, where the knob was.
  func ghostKnob(_ c: CGPoint, _ kr: CGFloat, _ draw: (CGPoint, CGFloat) -> Void) {
    context.saveGState()
    context.setAlpha(MeterPaint.ghostAlpha)
    context.beginTransparencyLayer(auxiliaryInfo: nil)
    draw(c, kr * MeterPaint.ghostSize)
    context.endTransparencyLayer()
    context.restoreGState()
  }

  /// The last throw's peak and stop: ghosts of the knob where it was, so they
  /// read as "where your last throw went" and never as targets. And the live
  /// peak, a dot in the lane.
  private func linearMarks(
    _ d: DialState, _ g: LinearMeter, lane: (CGFloat, CGFloat), knob: (x: CGFloat, r: CGFloat), live: Bool,
    lw: CGFloat
  ) {
    for a in [d.lastBack.map { -$0 }, d.lastStop].compactMap({ $0 }) {
      ghostKnob(CGPoint(x: knob.x, y: g.y(arm: max(-180, min(180, a)))), knob.r) { c, r in
        woodKnob(c, r, held: false, lw: lw * 0.6)
      }
    }
    let laneC = (lane.0 + lane.1) / 2
    let dr = g.laneWidth * 0.26
    func dot(_ a: Double, solid: Bool) {
      let p = CGPoint(x: laneC, y: g.y(arm: max(-180, min(180, a))))
      disk(p, dr + lw, paper)
      disk(p, dr - lw * 0.5, ink)
    }
    if live && d.back > 0 { dot(-min(180, d.back), solid: true) }
  }
}

extension PracticeHUD {
  /// The heads-up display's words (ThrowHud.swift; the web's throw-hud.js): white with a
  /// black outline and no plate, beside the knob away from the finger, laid out by
  /// `ThrowHud.wordsLayout` (the other side, or two smaller lines, where there is no room).
  func hudWords(
    _ g: LinearMeter, _ d: DialState, lines: [String], width: CGFloat, alpha: CGFloat, fill paint: UIColor = .white
  ) {
    guard alpha > 0 else { return }
    let scale = Self.textScale
    func font(_ size: CGFloat) -> UIFont {
      let s = (size * scale).rounded()
      return UIFont(name: "LondrinaSolid-Black", size: s) ?? .boldSystemFont(ofSize: s)
    }
    guard
      let w = ThrowHud.wordsLayout(
        g, d, lines: lines, width: width,
        measure: { text, size in (text as NSString).size(withAttributes: [.font: font(size)]).width })
    else { return }
    let f = font(w.size)
    // the web's 3.5 px stroke under the fill: strokeWidth is a percent of the font's size
    let outline: [NSAttributedString.Key: Any] = [
      .font: f, .strokeColor: UIColor.black, .strokeWidth: 3.5 / f.pointSize * 100,
    ]
    context.saveGState()
    context.setAlpha(alpha)
    context.setLineJoin(.round)
    for (i, text) in w.rows.enumerated() {
      // the thrower's colour is the first row's only (the prompt, or WATCH)
      let fill: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: i == 0 ? paint : UIColor.white]
      let s = (text as NSString).size(withAttributes: fill)
      let p = w.points[i]
      let origin = CGPoint(x: w.right ? p.x - s.width : p.x, y: p.y - s.height / 2)
      (text as NSString).draw(at: origin, withAttributes: outline)
      (text as NSString).draw(at: origin, withAttributes: fill)
    }
    context.restoreGState()
  }

  /// Words at a point (the foot line): white with a black outline, ending at `p` when
  /// `right`.
  func hudWords(_ text: String, at p: CGPoint, right: Bool, alpha: CGFloat, fill paint: UIColor = .white) {
    guard !text.isEmpty, alpha > 0 else { return }
    let size = (ThrowHud.tune.text * Self.textScale).rounded()
    let font = UIFont(name: "LondrinaSolid-Black", size: size) ?? .boldSystemFont(ofSize: size)
    let outline: [NSAttributedString.Key: Any] = [
      .font: font, .strokeColor: UIColor.black, .strokeWidth: 3.5 / size * 100,
    ]
    let fill: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: paint]
    let s = (text as NSString).size(withAttributes: fill)
    let origin = CGPoint(x: right ? p.x - s.width : p.x, y: p.y - s.height / 2)
    context.saveGState()
    context.setAlpha(alpha)
    context.setLineJoin(.round)
    (text as NSString).draw(at: origin, withAttributes: outline)
    (text as NSString).draw(at: origin, withAttributes: fill)
    context.restoreGState()
  }

}
