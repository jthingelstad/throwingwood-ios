import KubbPitch

/// The two moments of attract mode worth counting (docs/TVOS.md "Attract mode"), sent as
/// anonymous counts with the rest (docs/ANALYTICS.md, `AppCounter`).
///
/// - `attract_started`: the start menu faded and the screensaver began (each time).
/// - `kiosk_joined`: someone scanned the screensaver's code and the TV took them to the
///   pitch's lobby.
@MainActor enum KioskEvents {
  enum Event {
    case attractStarted
    case kioskJoined

    var action: CountedAction {
      switch self {
      case .attractStarted: .attractStarted
      case .kioskJoined: .kioskJoined
      }
    }
  }

  static func note(_ event: Event) {
    AppCounter.shared.count(.action(event.action))
  }
}
