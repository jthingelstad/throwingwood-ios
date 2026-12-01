import Accelerate
import CoreGraphics
import Foundation
import KubbEngine
import simd
#if os(iOS)
import UIKit
#endif

/// Reprojects Beach's material ink while the end camera rotates about a fixed eye.
final class TerrainInkWarp: @unchecked Sendable {
  static let shared = TerrainInkWarp()
  private let lock = NSLock()
  private let budget = 24 * 1024 * 1024
  private let color = CGColorSpace(name: CGColorSpace.sRGB)!

  private struct Atlas {
    let projection: PitchProjection
    let bounds: CGRect
    let raster: CGContext
  }

  private var previous: PitchProjection?
  private var previousScale = 0.0
  private var atlas: Atlas?
  private let output = OutputPool()
  private var observers: [NSObjectProtocol] = []

  init() {
    #if os(iOS)
    let notifications: [Notification.Name] = [
      UIApplication.didReceiveMemoryWarningNotification, UIApplication.didEnterBackgroundNotification
    ]
    observers = notifications.map { name in
      NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] _ in
        self?.clear()
      }
    }
    #endif
  }

  deinit {
    for observer in observers { NotificationCenter.default.removeObserver(observer) }
  }

  func clear() {
    lock.withLock { evict() }
  }

  // A provider may outlive CGContext.draw in UIKit's recording context.
  // Recycle only when the last image using the storage releases the provider.
  private final class OutputPool {
    private let lock = NSLock()
    private let limit = 32 * 1024 * 1024
    private var allocated = 0
    private var generation = 0
    private var available: [(UnsafeMutableRawPointer, Int)] = []

    final class Lease {
      let data: UnsafeMutableRawPointer
      let count: Int
      private let pool: OutputPool
      private let generation: Int

      init(_ data: UnsafeMutableRawPointer, _ count: Int, generation: Int, pool: OutputPool) {
        self.data = data
        self.count = count
        self.pool = pool
        self.generation = generation
      }

      deinit { pool.recycle(data, count, generation: generation) }
    }

    func acquire(_ count: Int) -> Lease? {
      lock.withLock {
        if let i = available.firstIndex(where: { $0.1 == count }) {
          return Lease(available.remove(at: i).0, count, generation: generation, pool: self)
        }
        deleteAvailable()
        guard count <= limit - allocated, let data = malloc(count) else { return nil }
        allocated += count
        return Lease(data, count, generation: generation, pool: self)
      }
    }

    private func recycle(_ data: UnsafeMutableRawPointer, _ count: Int, generation: Int) {
      lock.withLock {
        if generation == self.generation {
          available.append((data, count))
        } else {
          free(data)
          allocated -= count
        }
      }
    }

    func clear() {
      lock.withLock {
        generation &+= 1
        deleteAvailable()
      }
    }

    private func deleteAvailable() {
      for (data, count) in available {
        free(data)
        allocated -= count
      }
      available.removeAll()
    }

    deinit { deleteAvailable() }
  }

  static func remap(_ point: CGPoint, from a: PitchProjection, to b: PitchProjection) -> (CGPoint, Double) {
    let uv = (V2(point.x, point.y) - a.principal) / (a.k * a.c.f)
    let ray = a.c.forward + a.c.right * uv.x - a.c.up * uv.y
    let p = V3(dot(ray, b.c.right), dot(ray, b.c.up), dot(ray, b.c.forward))
    return (b.screen(p), p.z)
  }

  private static func corners(_ rect: CGRect) -> [CGPoint] {
    [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
     CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
  }

  private static func footprint(_ g: PitchGround, _ p: PitchProjection) -> CGRect {
    let x1 = g.x0 + Double(g.nx - 1) * g.step, y1 = g.y0 + Double(g.ny - 1) * g.step
    var vertices: [V3] = []
    for z in [g.bottom, g.top] {
      for y in [g.y0, y1] {
        for x in [g.x0, x1] {
          let point = p.turned ? V3(-x, 8 - y, Double(z) / 1000) : V3(x, y, Double(z) / 1000)
          vertices.append(p.view(point))
        }
      }
    }
    var bounds = CGRect.null
    func include(_ v: V3) {
      bounds = bounds.union(CGRect(origin: p.screen(v), size: .zero))
    }
    for (i, a) in vertices.enumerated() {
      if a.z >= PitchProjection.near { include(a) }
      for bit in [1, 2, 4] where i & bit == 0 {
        let b = vertices[i | bit]
        if (a.z >= PitchProjection.near) != (b.z >= PitchProjection.near) {
          include(a + (b - a) * ((PitchProjection.near - a.z) / (b.z - a.z)))
        }
      }
    }
    return bounds.intersection(CGRect(origin: .zero, size: p.size))
  }

  /// A grounded ray cannot leave the near clip in either pose. Use the highest
  /// terrain and the steepest corner ray to bound every visible ray's depth.
  private static func inFront(_ g: PitchGround, _ p: PitchProjection, _ bounds: CGRect) -> Bool {
    let height = p.c.eye.z - Double(g.top) / 1000
    guard height > 0 else { return false }
    return corners(bounds).allSatisfy { point in
      let uv = (V2(point.x, point.y) - p.principal) / (p.k * p.c.f)
      let ray = p.c.forward + p.c.right * uv.x - p.c.up * uv.y
      return ray.z >= 0 || height > -ray.z * PitchProjection.near
    }
  }

  private func bitmap(_ width: Int, _ height: Int) -> CGContext? {
    CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
      space: color, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
  }

  func draw(_ target: CGContext, projection: PitchProjection, ground: PitchGround, material: GroundMaterial) -> Bool {
    let transform = target.ctm
    let scale = hypot(transform.a, transform.b)
    guard abs(hypot(transform.c, transform.d) - scale) < 1e-6,
      abs(transform.a * transform.c + transform.b * transform.d) < 1e-6
    else {
      clear()
      return false
    }
    guard let image = image(for: projection, ground: ground, material: material, scale: scale) else {
      return false
    }
    composite(image, in: CGRect(origin: .zero, size: projection.size), to: target)
    return true
  }

  func image(for p: PitchProjection, ground g: PitchGround, material: GroundMaterial, scale: Double) -> CGImage? {
    lock.withLock {
      guard p.c.kind == "end", g.scene == "beach", (1...3).contains(scale),
        p.size.width > 0, p.size.height > 0, p.size.width * p.size.height * scale * scale <= 6_291_456
      else {
        evict()
        return nil
      }
      defer {
        previous = p
        previousScale = scale
      }
      guard let last = previous, last.terrain === g, last.c.eye == p.c.eye,
        last.turned == p.turned, last.size == p.size, previousScale == scale
      else {
        evict()
        return nil
      }
      guard last.c.forward != p.c.forward || last.c.right != p.c.right ||
              last.c.up != p.c.up || last.principal != p.principal || atlas != nil
      else { return nil }

      let visible = Self.footprint(g, p)
      guard !visible.isNull, !visible.isEmpty, Self.inFront(g, p, visible) else { return nil }
      if let atlas, covers(atlas, to: p, visible: visible, scale: scale) {
        return warped(atlas, to: p, scale: scale)
      }

      // Re-anchor to the live frame. Keep one bounded backing raster.
      atlas = nil
      let area = 4 * scale * scale * visible.width * visible.height
      let margin = min(0.24, (sqrt(0.98 * Double(budget) / area) - 1) / 2)
      guard margin > 0.01 else { return nil }
      let expanded = visible.insetBy(dx: -visible.width * margin, dy: -visible.height * margin)
      let bounds = CGRect(
        x: floor(expanded.minX * scale) / scale, y: floor(expanded.minY * scale) / scale,
        width: (ceil(expanded.maxX * scale) - floor(expanded.minX * scale)) / scale,
        height: (ceil(expanded.maxY * scale) - floor(expanded.minY * scale)) / scale)
      guard Self.inFront(g, p, bounds),
        let raster = bitmap(Int((bounds.width * scale).rounded()), Int((bounds.height * scale).rounded())),
        raster.bytesPerRow * raster.height <= budget
      else { return nil }
      raster.translateBy(x: 0, y: bounds.height * scale)
      raster.scaleBy(x: scale, y: -scale)
      raster.translateBy(x: -bounds.minX, y: -bounds.minY)
      Painter(ctx: raster, projection: p).paintTerrainContours(material)
      let anchor = Atlas(projection: p, bounds: bounds, raster: raster)
      atlas = anchor
      return warped(anchor, to: p, scale: scale)
    }
  }

  private func composite(_ image: CGImage, in bounds: CGRect, to target: CGContext) {
    target.saveGState()
    target.translateBy(x: 0, y: bounds.minY + bounds.maxY)
    target.scaleBy(x: 1, y: -1)
    target.interpolationQuality = .none
    target.draw(image, in: bounds)
    target.restoreGState()
  }

  private func evict() {
    previous = nil
    atlas = nil
    output.clear()
  }

  private func covers(_ atlas: Atlas, to p: PitchProjection, visible: CGRect, scale: Double) -> Bool {
    let checked = atlas.bounds.insetBy(dx: 2 / scale, dy: 2 / scale)
    return Self.corners(visible).allSatisfy { point in
      let (source, depth) = Self.remap(point, from: p, to: atlas.projection)
      return depth > 0 && checked.contains(source)
    }
  }

  private func warped(_ atlas: Atlas, to p: PitchProjection, scale: Double) -> CGImage? {
    let dest = Self.corners(atlas.bounds).map { Self.remap($0, from: atlas.projection, to: p) }
    guard dest.allSatisfy({ $0.1 > 0 && $0.0.x.isFinite && $0.0.y.isFinite }) else { return nil }

    let source = atlas.raster
    let w = (p.size.width * scale).rounded(), h = (p.size.height * scale).rounded()
    guard w >= 1, h >= 1, w * h <= 6_291_456 else { return nil }
    // vImage maps source to destination with the origin at bottom left.
    let to = dest.map { (Float($0.0.x * scale), Float(h - $0.0.y * scale)) }
    let from: [(Float, Float)] = [(0, Float(source.height)), (Float(source.width), Float(source.height)),
      (Float(source.width), 0), (0, 0)]
    var warp = vImage_PerpsectiveTransform()
    let transformError = from.withUnsafeBufferPointer { a in
      to.withUnsafeBufferPointer { b in vImageGetPerspectiveWarp(a.baseAddress!, b.baseAddress!, &warp, 0) }
    }
    guard transformError == kvImageNoError else { return nil }
    let width = Int(w), height = Int(h), stride = Int(w) * 4
    guard let a = source.data, let lease = output.acquire(stride * height) else { return nil }
    var input = vImage_Buffer(data: a, height: UInt(source.height), width: UInt(source.width), rowBytes: source.bytesPerRow)
    var output = vImage_Buffer(data: lease.data, height: UInt(height), width: UInt(width), rowBytes: stride)
    var transparent: [UInt8] = [0, 0, 0, 0]
    let error = transparent.withUnsafeMutableBufferPointer { pixel in
      vImagePerspectiveWarp_ARGB8888(&input, &output, nil, &warp,
        vImage_WarpInterpolation(kvImageInterpolationLinear), pixel.baseAddress!, vImage_Flags(kvImageBackgroundColorFill))
    }
    guard error == kvImageNoError else { return nil }
    let owner = Unmanaged.passRetained(lease)
    guard let provider = CGDataProvider(dataInfo: owner.toOpaque(), data: lease.data, size: lease.count,
      releaseData: { info, _, _ in
        if let info { Unmanaged<OutputPool.Lease>.fromOpaque(info).release() }
      })
    else {
      owner.release()
      return nil
    }
    return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: stride,
      space: color, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider,
      decode: nil, shouldInterpolate: false, intent: .defaultIntent)
  }
}
