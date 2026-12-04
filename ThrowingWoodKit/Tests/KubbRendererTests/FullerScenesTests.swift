import CoreGraphics
import Foundation
import ImageIO
import Testing

@testable import KubbRenderer

// Park, Techno and Camping's scenery (FullerScenes.swift, the web's park.js, arena.js and
// woods.js of web 1.36.0): its tables are the web's, it is drawn only when asked for, it
// moves with time and holds still under Reduce Motion.

private func bitmap(_ w: Int, _ h: Int) -> CGContext {
  let ctx = CGContext(
    data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.translateBy(x: 0, y: Double(h))
  ctx.scaleBy(x: 1, y: -1)
  return ctx
}
private func bytes(_ ctx: CGContext) -> [UInt8] {
  let n = ctx.bytesPerRow * ctx.height
  return Array(UnsafeBufferPointer(start: ctx.data!.assumingMemoryBound(to: UInt8.self), count: n))
}
/// PITCH_RENDER_OUT=<dir> writes the picture for a look at it.
private func keep(_ ctx: CGContext, _ name: String) {
  #if os(macOS)
    guard let dir = ProcessInfo.processInfo.environment["PITCH_RENDER_OUT"], let image = ctx.makeImage()
    else { return }
    let dest = URL(fileURLWithPath: dir).appendingPathComponent(name + ".png")
    if let w = CGImageDestinationCreateWithURL(dest as CFURL, "public.png" as CFString, 1, nil) {
      CGImageDestinationAddImage(w, image, nil)
      CGImageDestinationFinalize(w)
    }
  #endif
}

private func campingScene() throws -> PitchScene {
  struct Camping: Decodable { let scene: PitchScene }
  let url = try #require(Bundle.module.url(forResource: "camping", withExtension: "json", subdirectory: "Fixtures/ground"))
  return try JSONDecoder().decode(Camping.self, from: Data(contentsOf: url)).scene
}

/// A level camera at a person's eyes behind the near baseline, looking down the pitch:
/// the most scenery in view (the web's scene-day.test.mjs drawLevel).
private let level = FreeCam.lookAt(px: 0, py: -4, pz: 1.6, tx: 0, ty: 40, tz: 1.2, f: 600, cx: 200, cy: 120)

private func draw(
  _ scene: PitchScene, _ look: String, scenery: Bool, time: Double = 1.5, reduced: Bool = false,
  camera: Camera = level
) -> [UInt8] {
  let ctx = bitmap(800, 480)
  PitchRenderer.draw(
    in: ctx, size: CGSize(width: 800, height: 480), camera: camera, scene: scene, look: look, time: time,
    reduced: reduced, scenery: scenery)
  keep(ctx, "fuller-\(look)-\(scenery ? "on" : "off")-\(time)\(reduced ? "-still" : "")")
  return bytes(ctx)
}

/// The drawing's own commands: a PDF recording's content streams (no dates, no ids). Two
/// pictures that must be the same are compared this way, never as pixels: Quartz can
/// rasterize the same commands a few pixels differently while other tests draw at the same
/// time (the full optimized suite, 2 runs in 4, 2026-12-04; the recorded commands were the
/// same byte for byte).
private func recording(_ scene: PitchScene, _ look: String, scenery: Bool, time: Double, reduced: Bool = false)
  -> [Data]
{
  let data = NSMutableData()
  var box = CGRect(x: 0, y: 0, width: 800, height: 480)
  guard let consumer = CGDataConsumer(data: data as CFMutableData),
    let ctx = CGContext(consumer: consumer, mediaBox: &box, nil)
  else { return [] }
  ctx.beginPDFPage(nil)
  ctx.translateBy(x: 0, y: 480)
  ctx.scaleBy(x: 1, y: -1)
  PitchRenderer.draw(
    in: ctx, size: box.size, camera: level, scene: scene, look: look, time: time, reduced: reduced,
    scenery: scenery)
  ctx.endPDFPage()
  ctx.closePDF()
  let pdf = data as Data
  var streams: [Data] = []
  var from = pdf.startIndex
  while let open = pdf.range(of: Data("stream\n".utf8), in: from..<pdf.endIndex),
    let close = pdf.range(of: Data("\nendstream".utf8), in: open.upperBound..<pdf.endIndex)
  {
    streams.append(pdf[open.upperBound..<close.lowerBound])
    from = close.upperBound
  }
  return streams
}

struct FullerScenesTests {
  @Test func theTablesAreTheWebs() {
    // the web's hash of a JavaScript number truncates it first: hash(7 + -0.62 * 10) is hash(0)
    #expect(sceneryHash(0.8) == woodHash(0))
    #expect(Park.treeList.count == 124)
    // from node, the web's park.js formulas over its scenery.js hash
    let first = Park.treeList[0], second = Park.treeList[1], third = Park.treeList[2]
    #expect(abs(first.x - 71.1371197225526) < 1e-9 && abs(first.y - 110.41009673266672) < 1e-9)
    #expect(abs(first.h - 7.792971626389772) < 1e-9)
    #expect(abs(second.x - 89.6921037894208) < 1e-9 && abs(second.y - 44.49373594252393) < 1e-9)
    #expect(abs(third.x - -63.33283280022442) < 1e-9 && abs(third.h - 7.783580743591301) < 1e-9)
    #expect(Arena.ridge.count == 120 && Arena.trails.count == 8)
    #expect(Arena.wallPieces.count == 13 + 17 + 13 + 17)
    // nothing stands in the field: every park thing and pine is off the pitch and its run-off
    for t in Park.things { #expect(abs(t.x) > 3.5 || t.y > 10.5 || t.y < -2.5) }
    let C = Night.clearing
    for p in Woods.pines { #expect(p.x < C.x0 || p.x > C.x1 || p.y < C.y0 || p.y > C.y1) }
  }

  @Test(arguments: ["day", "neon", "night"])
  func theSceneryIsDrawnOnlyWhenAskedFor(_ look: String) throws {
    let scene = try campingScene()
    #expect(draw(scene, look, scenery: true) != draw(scene, look, scenery: false))
  }

  /// The Park's clouds and Techno's trails move; Camping's woods do not (the fire lights
  /// them from a fixed point, Jamie 2026-12-04), so only its flame flickers, off this view.
  @Test(arguments: ["day", "neon", "night"])
  func itMovesAndIsStillUnderReduceMotion(_ look: String) throws {
    let scene = try campingScene()
    // as recorded drawing, not pixels: Camping's still woods drawn twice came out a few
    // pixels apart while other tests drew (recording's note)
    let moved = recording(scene, look, scenery: true, time: 1.5) != recording(scene, look, scenery: true, time: 9.5)
    #expect(moved == PitchRenderer.sceneryMoves(look), "\(look)")
    let still = recording(scene, look, scenery: true, time: 1.5, reduced: true)
    #expect(!still.isEmpty && still == recording(scene, look, scenery: true, time: 9.5, reduced: true))
  }

  @Test func theBareDayIsUnchanged() throws {
    // an app icon and the snapshot tests draw the day with no scenery: the same picture
    // whether or not time passes
    let scene = try campingScene()
    let bare = recording(scene, "day", scenery: false, time: 0)
    #expect(!bare.isEmpty && bare == recording(scene, "day", scenery: false, time: 9))
  }
}
