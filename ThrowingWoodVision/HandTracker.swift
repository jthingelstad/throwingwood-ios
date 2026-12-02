import ARKit
import QuartzCore
import simd

/// The hands, from ARKit, as a pinch point and whether the fingers are closed. Only on a
/// headset that allows hand tracking; elsewhere (the simulator) `available` stays false and
/// the wood is taken with a pinch-and-drag gesture instead.
@MainActor final class HandTracker {
  struct Hand {
    let left: Bool
    /// Between the thumb tip and the index tip, in the space's coordinates.
    let pinch: SIMD3<Float>
    let gap: Float
    let time: TimeInterval
  }

  private let session = ARKitSession()
  private let hands = HandTrackingProvider()
  private let world = WorldTrackingProvider()
  private(set) var available = false
  private(set) var worldTracking = false

  /// Runs until cancelled, calling `update` for each tracked hand.
  func run(_ update: @escaping @MainActor (Hand) -> Void) async {
    var providers: [any DataProvider] = []
    if WorldTrackingProvider.isSupported { providers.append(world) }
    if HandTrackingProvider.isSupported {
      let auth = await session.requestAuthorization(for: [.handTracking])
      if auth[.handTracking] == .allowed { providers.append(hands) }
    }
    guard !providers.isEmpty else { return }
    do { try await session.run(providers) } catch { return }
    worldTracking = providers.contains { $0 is WorldTrackingProvider }
    guard providers.contains(where: { $0 is HandTrackingProvider }) else { return }
    available = true
    for await event in hands.anchorUpdates {
      let anchor = event.anchor
      guard anchor.isTracked, let skeleton = anchor.handSkeleton else { continue }
      let thumb = skeleton.joint(.thumbTip), index = skeleton.joint(.indexFingerTip)
      guard thumb.isTracked, index.isTracked else { continue }
      let m = anchor.originFromAnchorTransform
      let a = (m * thumb.anchorFromJointTransform).columns.3
      let b = (m * index.anchorFromJointTransform).columns.3
      let pa = SIMD3<Float>(a.x, a.y, a.z), pb = SIMD3<Float>(b.x, b.y, b.z)
      update(Hand(left: anchor.chirality == .left, pinch: (pa + pb) / 2, gap: simd_distance(pa, pb), time: event.timestamp))
    }
    available = false
  }

  /// The head now: where it is and the way it faces, in the space's coordinates.
  func head() -> (position: SIMD3<Float>, forward: SIMD3<Float>)? {
    guard worldTracking, let d = world.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()), d.isTracked else { return nil }
    let m = d.originFromAnchorTransform
    return (SIMD3<Float>(m.columns.3.x, m.columns.3.y, m.columns.3.z), -SIMD3<Float>(m.columns.2.x, m.columns.2.y, m.columns.2.z))
  }

  func stop() { session.stop() }
}
