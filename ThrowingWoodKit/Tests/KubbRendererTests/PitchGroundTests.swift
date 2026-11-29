import CoreGraphics
import Foundation
import ImageIO
import KubbEngine
import XCTest

@testable import KubbRenderer

final class PitchGroundTests: XCTestCase {
  struct Fixture: Decodable {
    let A, B: PitchScene
    let ground: PitchGround
    let camera: Camera
  }

  private func fixture(_ scene: String) throws -> Fixture {
    let url = try XCTUnwrap(
      Bundle.module.url(forResource: scene, withExtension: "json", subdirectory: "Fixtures/ground"))
    return try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
  }

  func testPitchCoordinatesAndTap() throws {
    let f = try fixture("mars")
    let g = f.ground
    XCTAssertEqual(g.obstacles?.count, 5)
    let size = CGSize(width: 640, height: 384)
    for side in ["A", "B"] {
      var scene = side == "A" ? f.A : f.B
      scene.terrain = g
      scene.frameSide = side
      let p = scene.projection(size, f.camera)
      // Pick an asymmetric wire sample and invert its projected screen position.
      let i = 4
      let j = 17
      let x = g.x0 + Double(i) * g.step
      let y = g.y0 + Double(j) * g.step
      let at = V3(side == "A" ? x : -x, side == "A" ? y : 8 - y, Double(g.h[j * g.nx + i]) / 1000)
      XCTAssertEqual(p.height(at.x, at.y), at.z, accuracy: 1e-12)
      let preview = MatchNeed.Pose(x: at.x, y: at.y, angle: 0, standing: true).piece(id: "a1")
      XCTAssertEqual(preview.placed(in: p).z, at.z + 0.075, accuracy: 1e-12)
      let item = try XCTUnwrap(scene.items.first)
      XCTAssertEqual(item.placed(in: p).z, item.z)
      let landed = try XCTUnwrap(p.ground(try XCTUnwrap(p.project(at))))
      XCTAssertEqual(landed.x, at.x, accuracy: 1e-7)
      XCTAssertEqual(landed.y, at.y, accuracy: 1e-7)
      let rock = try XCTUnwrap(g.obstacles?.first)
      XCTAssertEqual(
        scene.fixtureCenter(rock),
        V3(side == "A" ? rock.x : -rock.x, side == "A" ? rock.y : 8 - rock.y, rock.z))
      scene.wide = true
      XCTAssertEqual(scene.fixtureCenter(rock), V3(rock.x, rock.y, rock.z))
      scene.heldRaise = true
      XCTAssertEqual(scene.fixtureCenter(rock).x, side == "A" ? rock.x : -rock.x)
    }
  }

  func testDefaultPracticePitchCanOmitItsScene() throws {
    let data = Data(#"{"flat":true,"x0":0,"y0":0,"step":1,"nx":2,"ny":2,"bottom":0,"top":0,"h":[0,0,0,0],"hard":[0,0,0,0],"thick":[0,0,0,0],"slopeX":[0,0,0,0],"slopeY":[0,0,0,0]}"#.utf8)
    let ground = try JSONDecoder().decode(PitchGround.self, from: data)
    XCTAssertNil(ground.scene)
    XCTAssertEqual(ground.height(x: 1, y: 1), 0)
  }

  func testScenePostcardsUseTheirOwnSurfaceAndSet() throws {
    let scene = try fixture("court").A
    for (id, surface, set) in [("mars", Surface.regolith, "nasa"), ("court", .acrylic, "classic"), ("snow", .snow, "minnesota")] {
      let card = scene.dressed(id)
      XCTAssertEqual(SceneID.shown(id), id)
      XCTAssertEqual(card.surface, surface)
      XCTAssertEqual(card.set, set)
    }
    XCTAssertNotNil(SceneEffects(look: "snow", reduced: true))
    XCTAssertNotNil(SceneEffects(look: "minnesota", reduced: true))
  }

  func testCourtBoardSurvivesNearPlaneClipping() throws {
    let f = try fixture("court")
    var s = f.A
    s.terrain = f.ground
    let camera = FreeCam.lookAt(px: 0, py: 1, pz: 1.5, tx: -3.5, ty: 5, tz: 0, f: 260, cx: 200, cy: 120)
    let p = s.projection(CGSize(width: 400, height: 240), camera)
    let box = try XCTUnwrap(f.ground.obstacles?.first { $0.id == "board1" })
    let piece = Piece(id: box.id, kind: box.kind, team: nil, x: box.x, y: box.y, z: box.z, qw: 1, qx: 0, qy: 0, qz: 0)
    let shape = Solid(piece, camera, halfSize: V3(box.hx, box.hy, box.hz))
    XCTAssertTrue(shape.corners.contains { p.project($0) == nil })
    XCTAssertNotNil(Projected(shape, p))
  }

  func testPinnedEngineUsesPlane() throws {
    let e = try Engine(appVersion: "test")
    _ = try e.call("new", json: #"{"mode":"practice"}"#)
    if !e.features.contains("ground") { XCTAssertNil(try e.pitchGround()) }
  }

  func testCourtAndMarsFromBothSides() throws {
    let size = CGSize(width: 840, height: 504)
    let camera = FreeCam.lookAt(
      px: 3.2, py: -8, pz: 6, tx: 0, ty: 3.5, tz: 0, f: 265, cx: 200, cy: 120)
    for id in ["court", "mars"] {
      let fixture = try fixture(id)
      XCTAssertEqual(fixture.ground.obstacles?.count, id == "court" ? 4 : 5)
      for side in ["A", "B"] {
        var scene = side == "A" ? fixture.A : fixture.B
        scene.terrain = fixture.ground
        scene.frameSide = side
        XCTAssertEqual(scene.items.filter { $0.kind == "stake" }.count, 6)
        let ctx = try XCTUnwrap(
          CGContext(
            data: nil, width: Int(size.width), height: Int(size.height),
            bitsPerComponent: 8, bytesPerRow: 4 * Int(size.width),
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.translateBy(x: 0, y: size.height)
        ctx.scaleBy(x: 1, y: -1)
        PitchRenderer.draw(in: ctx, size: size, camera: camera, scene: scene)
        let image = try XCTUnwrap(ctx.makeImage())
        // At the upper face centre of a near rock or the far board, the shape
        // occupies its published screen position; a terrain-only image fails.
        let box = try XCTUnwrap(
          fixture.ground.obstacles?.first(where: {
            id == "mars" ? $0.id == "rock2" : $0.id == (side == "A" ? "board4" : "board3")
          }))
        let center = scene.fixtureCenter(box)
        let p = try XCTUnwrap(scene.projection(size, camera).project(center + V3(0, 0, box.hz)))
        let pixels = ctx.data!.assumingMemoryBound(to: UInt8.self)
        let rgb = id == "mars" ? [209, 139, 99] : [194, 208, 204]
        var found = false
        for y in max(0, Int(p.y) - 4)...min(Int(size.height) - 1, Int(p.y) + 4) {
          for x in max(0, Int(p.x) - 4)...min(Int(size.width) - 1, Int(p.x) + 4) {
            let k = y * ctx.bytesPerRow + 4 * x
            if (0..<3).allSatisfy({ abs(Int(pixels[k + $0]) - rgb[$0]) <= 12 }) { found = true }
          }
        }
        XCTAssertTrue(found, "\(id) side \(side) fixture at \(p)")
        let data = NSMutableData()
        let output = try XCTUnwrap(
          CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(output, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(output))
        let attachment = XCTAttachment(data: data as Data, uniformTypeIdentifier: "public.png")
        attachment.name = "\(id)-\(side)"
        attachment.lifetime = .keepAlways
        add(attachment)
      }
    }
  }
}
