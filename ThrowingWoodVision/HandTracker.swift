import ARKit
import KubbRenderer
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

  /// World tracking runs from the start, apart from the hands, so the head is known while
  /// the hand tracking permission is still being asked.
  private let worldSession = ARKitSession()
  private let handSession = ARKitSession()
  private let world = WorldTrackingProvider()
  private(set) var available = false
  /// Whether the swing can see the hands, for the coach line and the board (`HandAccess`):
  /// told to `onAccess` as it changes.
  private(set) var access = HandAccess.asking {
    didSet { if access != oldValue { onAccess?(access) } }
  }
  var onAccess: ((HandAccess) -> Void)?
  private(set) var worldTracking = false
  /// This device has no world tracking (the simulator may not): the space's origin stands in.
  static var noWorldTracking: Bool { !WorldTrackingProvider.isSupported }

  /// Starts world tracking at once (head poses for placing the pitch).
  func startWorld() async {
    guard WorldTrackingProvider.isSupported, !worldTracking else { return }
    do {
      try await worldSession.run([world])
      worldTracking = true
    } catch {}
  }

  /// Runs until cancelled, calling `update` for each tracked hand. Says why when it cannot
  /// (`access`): no hand tracking on this device, the permission refused (at the question or
  /// later in Settings), a provider that would not start, or one that stopped, which is
  /// started again a little later while the space stays open.
  func run(_ update: @escaping @MainActor (Hand) -> Void) async {
    await startWorld()
    guard HandTrackingProvider.isSupported else { access = .unsupported; return }
    let auth = await handSession.requestAuthorization(for: [.handTracking])
    guard auth[.handTracking] == .allowed else { access = .denied; return }
    // a permission taken away in Settings while the space is open
    let watch = Task { [weak self, handSession] in
      for await event in handSession.events {
        if case .authorizationChanged(let type, let status) = event, type == .handTracking, status == .denied {
          self?.access = .denied
        }
      }
    }
    defer { watch.cancel() }
    while !Task.isCancelled {
      // a provider runs once: a stopped one is replaced, never run again
      let hands = HandTrackingProvider()
      do { try await handSession.run([hands]) } catch {
        let now = await handSession.queryAuthorization(for: [.handTracking])
        access = now[.handTracking] == .denied ? .denied : .failed
        return
      }
      available = true
      if access != .denied { access = .tracking }
      await follow(hands, update)
      available = false
      if Task.isCancelled || access == .denied { return }
      access = .lost
      try? await Task.sleep(for: .seconds(2))
    }
  }

  private func follow(_ hands: HandTrackingProvider, _ update: @escaping @MainActor (Hand) -> Void) async {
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
  }

  /// A hand has been seen again (`unseen` ends), or none for a long while with a throw
  /// waiting (the rig's clock decides).
  func seen(_ inView: Bool) {
    guard available, access == .tracking || access == .unseen else { return }
    access = inView ? .tracking : .unseen
  }

  /// The head now: where it is and the way it faces, in the space's coordinates.
  func head() -> (position: SIMD3<Float>, forward: SIMD3<Float>)? {
    guard worldTracking, let d = world.queryDeviceAnchor(atTimestamp: CACurrentMediaTime()), d.isTracked else { return nil }
    let m = d.originFromAnchorTransform
    return (SIMD3<Float>(m.columns.3.x, m.columns.3.y, m.columns.3.z), -SIMD3<Float>(m.columns.2.x, m.columns.2.y, m.columns.2.z))
  }

  func stop() {
    handSession.stop()
    worldSession.stop()
  }
}
