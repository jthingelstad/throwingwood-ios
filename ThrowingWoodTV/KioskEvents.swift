/// The two moments of attract mode worth counting (docs/TVOS.md "Attract mode"). The
/// counter itself is being added separately; this is where it is called from, and today it
/// does nothing: no network, nothing stored.
///
/// - `attract_started`: the start menu faded and the screensaver began (each time).
/// - `kiosk_joined`: someone scanned the screensaver's code and the TV took them to the
///   pitch's lobby.
enum KioskEvents {
  enum Event: String {
    case attractStarted = "attract_started"
    case kioskJoined = "kiosk_joined"
  }

  static func note(_ event: Event) {
    // the analytics counter's call goes here
  }
}
