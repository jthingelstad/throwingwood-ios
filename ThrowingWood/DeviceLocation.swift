import CoreLocation
import KubbPitch

/// The device's location for a pitch's place and Pitches near me (2.1; Jamie,
/// 2026-12-09: approximate location, asked only when the player taps USE MY LOCATION;
/// the web's src/net/where.js). When in use only, at reduced accuracy, one fix at a
/// time, rounded to 0.01 degree (`PitchPoint`) before anything else sees it. Never kept,
/// never sent anywhere but the api call it was asked for.
@MainActor final class DeviceLocation: NSObject, CLLocationManagerDelegate {
  static let shared = DeviceLocation()
  private let manager = CLLocationManager()
  private var waiting: [CheckedContinuation<PitchPoint, Error>] = []
  private var asking = false

  override init() {
    super.init()
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyReduced
  }

  /// Already allowed (no question would show): Near me may use it without a tap.
  var allowed: Bool {
    let status = manager.authorizationStatus
    return status == .authorizedWhenInUse || status == .authorizedAlways
  }

  /// One fix: asks for permission first when it has not been asked. Throws `denied`
  /// when the person said no (or Settings forbids it) and `no-fix` when none came.
  func locate() async throws -> PitchPoint {
    switch manager.authorizationStatus {
    case .denied, .restricted: throw PitchError("denied")
    default: break
    }
    return try await withCheckedThrowingContinuation { answer in
      waiting.append(answer)
      guard !asking else { return }
      asking = true
      if manager.authorizationStatus == .notDetermined {
        manager.requestWhenInUseAuthorization()  // the fix is asked once it is answered
      } else {
        manager.requestLocation()
      }
    }
  }

  private func finish(_ result: Result<PitchPoint, Error>) {
    asking = false
    let all = waiting
    waiting.removeAll()
    for w in all { w.resume(with: result) }
  }

  nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    let status = manager.authorizationStatus
    Task { @MainActor in
      guard self.asking else { return }
      switch status {
      case .authorizedWhenInUse, .authorizedAlways: self.manager.requestLocation()
      case .denied, .restricted: self.finish(.failure(PitchError("denied")))
      default: break  // not answered yet
      }
    }
  }

  nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    let c = locations.last?.coordinate
    Task { @MainActor in
      if let c, let point = PitchPoint(lat: c.latitude, lon: c.longitude) {
        self.finish(.success(point))
      } else {
        self.finish(.failure(PitchError("no-fix")))
      }
    }
  }

  nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    let denied = (error as? CLError)?.code == .denied
    Task { @MainActor in self.finish(.failure(PitchError(denied ? "denied" : "no-fix"))) }
  }
}
