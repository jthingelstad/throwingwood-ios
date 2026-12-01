import CoreGraphics
import Foundation
import KubbEngine
import simd
import Testing
@testable import KubbRenderer

struct TerrainInkWarpTests {
  private struct Fixture: Decodable { let ground: PitchGround }

  private func ground() throws -> PitchGround {
    let url = try #require(Bundle.module.url(forResource: "beach", withExtension: "json", subdirectory: "Fixtures/ground"))
    return try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url)).ground
  }

  private func projection(_ ground: PitchGround, yaw: Double, size: CGSize = CGSize(width: 834, height: 1210),
    eye: V3 = V3(0, -1.2, 1.6), kind: String = "end", turned: Bool = false) -> PitchProjection
  {
    let angle = 0.22
    let forward = V3(sin(yaw) * cos(angle), cos(yaw) * cos(angle), -sin(angle))
    let right = V3(cos(yaw), -sin(yaw), 0)
    let up = cross(right, forward)
    let camera = Camera(px: eye.x, py: eye.y, pz: eye.z,
      fx: forward.x, fy: forward.y, fz: forward.z, rx: right.x, ry: right.y, rz: right.z,
      ux: up.x, uy: up.y, uz: up.z, f: 315, cx: 310, cy: 25, kind: kind)
    var result = PitchProjection(size: size, camera: camera, letterbox: true)
    result.terrain = ground
    result.turned = turned
    return result
  }

  private func imageBytes(_ image: CGImage) throws -> Data {
    try #require(image.dataProvider?.data) as Data
  }

  @Test func changesOfGroundAndCameraUseVectorFallback() throws {
    let g = try ground(), m = GroundMaterial.drawing(g)
    let cache = TerrainInkWarp()
    let p0 = projection(g, yaw: 0.21)
    let p1 = projection(g, yaw: 0.23)
    #expect(cache.image(for: p0, ground: g, material: m, scale: 1) == nil)
    #expect(cache.image(for: p0, ground: g, material: m, scale: 1) == nil, "stationary camera")
    #expect(cache.image(for: p1, ground: g, material: m, scale: 1) != nil)
    #expect(cache.image(for: projection(g, yaw: 0.24, eye: V3(0.1, -1.2, 1.6)),
      ground: g, material: m, scale: 1) == nil)
    #expect(cache.image(for: projection(g, yaw: 0.24, kind: "raise"),
      ground: g, material: m, scale: 1) == nil)
    #expect(cache.image(for: p0, ground: g, material: m, scale: 1) == nil)
    #expect(cache.image(for: p1, ground: g, material: m, scale: 1) != nil)
    #expect(cache.image(for: projection(g, yaw: 0.24, turned: true),
      ground: g, material: m, scale: 1) == nil)
    #expect(cache.image(for: p0, ground: g, material: m, scale: 1) == nil)
    #expect(cache.image(for: p1, ground: g, material: m, scale: 1) != nil)
    let restored = try ground()
    #expect(cache.image(for: projection(restored, yaw: 0.24), ground: restored,
      material: GroundMaterial.drawing(restored), scale: 1) == nil)
    // At ground level the reprojected near clipping would differ between poses.
    let lowEye = V3(0, -1.2, 0)
    #expect(cache.image(for: projection(g, yaw: 0.21, eye: lowEye), ground: g, material: m, scale: 1) == nil)
    #expect(cache.image(for: projection(g, yaw: 0.23, eye: lowEye), ground: g, material: m, scale: 1) == nil)
  }

  @Test func outputRemainsImmutableWhileCoreGraphicsRetainsIt() throws {
    let g = try ground(), m = GroundMaterial.drawing(g)
    let cache = TerrainInkWarp()
    func image(_ yaw: Double) -> CGImage? {
      cache.image(for: projection(g, yaw: yaw), ground: g, material: m, scale: 2)
    }
    #expect(image(0.21) == nil)
    let held = try #require(image(0.22))
    let initial = try imageBytes(held)
    var later = try #require(image(0.23))
    #expect(try imageBytes(later) != initial)
    #expect(image(0.24) == nil, "two leased iPad-sized images exhaust the pool")
    for yaw in [0.24, 0.25, 0.26] {
      later = held
      later = try #require(image(yaw))
      #expect(try imageBytes(later) != initial)
    }
    cache.clear()
    #expect(try imageBytes(held) == initial)
  }

  @Test func warmInkCompositesAtTheCurrentProjection() throws {
    let g = try ground(), m = GroundMaterial.drawing(g)
    let cache = TerrainInkWarp()
    let size = CGSize(width: 417, height: 605)
    let p0 = projection(g, yaw: 0.21, size: size)
    let p1 = projection(g, yaw: 0.23, size: size)
    let p2 = projection(g, yaw: 0.25, size: size)
    func makeContext() throws -> CGContext {
      let result = try #require(CGContext(data: nil, width: Int(size.width), height: Int(size.height),
        bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
      result.translateBy(x: 0, y: size.height)
      result.scaleBy(x: 1, y: -1)
      return result
    }
    let output = try makeContext(), vector = try makeContext()
    #expect(!cache.draw(output, projection: p0, ground: g, material: m))
    #expect(cache.draw(output, projection: p1, ground: g, material: m))
    output.clear(CGRect(origin: .zero, size: size))
    #expect(cache.draw(output, projection: p2, ground: g, material: m))
    Painter(ctx: vector, projection: p2).paintTerrainContours(m)
    let a = try imageBytes(#require(output.makeImage()))
    let b = try imageBytes(#require(vector.makeImage()))
    let severe = zip(a, b).count { abs(Int($0.0) - Int($0.1)) > 12 }
    #expect(a != b, "the image has sampled contour edges")
    #expect(b.contains { $0 > 0 }, "the view contains terrain ink")
    #expect(Double(severe) / Double(a.count) < 0.005)
  }
}
