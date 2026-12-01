import KubbRenderer
import UIKit

/// The pickup and its relative release mark stay away from the target.
struct DirectHUD {
  static let instructions = "Tap the pitch to aim. Pull back and swipe through, then lift. Start on the wood to use the same aim."
  let bounds: CGRect
  let safe: UIEdgeInsets
  let side: MeterSide

  var wood: CGPoint {
    CGPoint(
      x: side == .left ? bounds.minX + safe.left + 43 : bounds.maxX - safe.right - 43,
      y: bounds.maxY - safe.bottom - min(121, max(91, bounds.height * 0.28)))
  }

  var region: CGRect { CGRect(x: wood.x - 38, y: wood.y - 29, width: 76, height: 58) }
  func hit(_ point: CGPoint) -> Bool { region.contains(point) }

  func travel(from point: CGPoint) -> Double {
    let nominal = min(156, max(106, min(bounds.width, bounds.height) * 0.31))
    return min(nominal, max(50, bounds.maxY - safe.bottom - point.y - 9))
  }

  @MainActor func draw(in ctx: CGContext, pitch: PitchSession, stroke: DirectStroke?) {
    let white = UIColor(red: 1, green: 0.96, blue: 0.82, alpha: 1)
    let amber = UIColor(red: 1, green: 0.73, blue: 0.31, alpha: 1)
    let ink = UIColor(white: 0.08, alpha: 0.90)
    let kubb = pitch.throwsKubb
    let resting = stroke == nil
    let armed = stroke?.armed == true
    let forward = (stroke?.forwardProgress ?? 0) > 10 / (stroke?.travel ?? 100)
    let guide = pitch.directGuide(
      in: bounds.size, draw: stroke.map { max(0.30, $0.draw) } ?? 1,
      finish: forward ? stroke?.finishTrim ?? 0 : 0, course: stroke?.heading.course ?? 0)
    ctx.saveGState()
    defer { ctx.restoreGState() }
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    if let first = guide.first, guide.count > 1 {
      let style = armed ? amber : white
      let width = armed ? min(5, 2 + 2 * (stroke?.draw ?? 0)) : 1.6
      line(ctx, [first] + guide.dropFirst(), ink.withAlphaComponent(0.68), width + 2)
      ctx.setLineDash(phase: 0, lengths: [7, 5])
      line(ctx, [first] + guide.dropFirst(), style.withAlphaComponent(armed ? 0.99 : 0.71), width)
      ctx.setLineDash(phase: 0, lengths: [])
    }

    if let stroke {
      let edge = side == .left ? 1.0 : -1.0
      let x = min(bounds.maxX - safe.right - 25, max(bounds.minX + safe.left + 25, stroke.start.point.x + edge * 34))
      let low = min(bounds.maxY - 12, stroke.start.point.y + stroke.travel)
      let high = max(bounds.minY + 14, stroke.finishMark - 0.34 * stroke.travel)
      let current = min(low, max(high, stroke.last.point.y))
      line(ctx, [CGPoint(x: x, y: high), CGPoint(x: x, y: low)], ink, 6)
      line(ctx, [CGPoint(x: x, y: high), CGPoint(x: x, y: low)], white.withAlphaComponent(0.64), 2)
      line(ctx, [CGPoint(x: x, y: stroke.start.point.y), CGPoint(x: x, y: current)], amber, 4)
      let mark = max(high, stroke.finishMark)
      let bar = [CGPoint(x: x - 11, y: mark), CGPoint(x: x + 11, y: mark)]
      line(ctx, bar, ink, 6)
      line(ctx, bar, white, 3)
      let heading = stroke.heading
      let trim = pitch.directSide(lean: heading.lean, bend: heading.bend)
      drawWood(ctx, at: CGPoint(x: x, y: current), kubb: kubb, trim: trim, fill: armed ? amber : white, ink: ink)
    } else {
      ctx.setFillColor(ink.cgColor)
      ctx.fillEllipse(in: CGRect(x: wood.x - 23, y: wood.y - 23, width: 46, height: 46))
      drawWood(ctx, at: wood, kubb: kubb, trim: pitch.sideStep ?? 0, fill: white, ink: ink)
    }

    let ready = stroke?.readyToRelease == true
    let caption = resting ? "PULL BACK · SWIPE THROUGH" : armed ? (ready ? "LIFT TO THROW" : "SWIPE THROUGH") : "PULL BACK"
    let alignX = side == .left ? bounds.minX + safe.left + 16 : bounds.maxX - safe.right - 16
    let words = NSAttributedString(string: caption, attributes: [
      .font: UIFont.monospacedSystemFont(ofSize: 10, weight: .semibold), .foregroundColor: white
    ])
    let size = words.size()
    let x = side == .left ? alignX : alignX - size.width
    let label = CGRect(x: x, y: wood.y + 31, width: size.width, height: size.height)
    ctx.setFillColor(ink.cgColor)
    ctx.addPath(UIBezierPath(roundedRect: label.insetBy(dx: -6, dy: -4), cornerRadius: 5).cgPath)
    ctx.fillPath()
    words.draw(in: label)
  }

  private func line(_ ctx: CGContext, _ points: [CGPoint], _ color: UIColor, _ width: CGFloat) {
    ctx.beginPath()
    ctx.addLines(between: points)
    ctx.setStrokeColor(color.cgColor)
    ctx.setLineWidth(width)
    ctx.strokePath()
  }

  private func drawWood(_ ctx: CGContext, at point: CGPoint, kubb: Bool, trim: Double, fill: UIColor, ink: UIColor) {
    ctx.saveGState()
    ctx.translateBy(x: point.x, y: point.y)
    if !kubb { ctx.rotate(by: trim * .pi / 180) }
    let body = CGRect(x: kubb ? -6 : -4, y: kubb ? -10 : -15, width: kubb ? 12 : 8, height: kubb ? 20 : 30)
    let shape = UIBezierPath(roundedRect: body, cornerRadius: kubb ? 2 : 4).cgPath
    ctx.addPath(shape)
    ctx.setFillColor(fill.cgColor)
    ctx.setStrokeColor(ink.cgColor)
    ctx.setLineWidth(2)
    ctx.drawPath(using: .fillStroke)
    if kubb, abs(trim) > 0.05 {
      let d = trim < 0 ? -1.0 : 1.0
      let radius = 11 + min(3, abs(trim))
      let tip = CGPoint(x: d * radius, y: -4)
      line(ctx, [CGPoint(x: -d * radius, y: -4), CGPoint(x: 0, y: -15), tip], fill, 2)
      line(ctx, [CGPoint(x: tip.x, y: -10), tip, CGPoint(x: tip.x - 5 * d, y: -5)], fill, 2)
    }
    ctx.restoreGState()
  }
}
