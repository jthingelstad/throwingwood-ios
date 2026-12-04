import Foundation
import SafariServices
import SwiftUI
import KubbRenderer

/// Your online games (`OnlineGames`, docs/ONLINE.md "Your online games"): a game this
/// device plays a side in is kept when it starts and given its result when it ends.
/// Kept on the device only, never sent.
extension GameModel {
  func keepOnlineGame() {
    guard let online, !online.observing, let n = online.controller.matchNumber,
      let side = online.controller.playingSide
    else { return }
    let sr = online.series()
    OnlineGames.started(
      code: online.link.code, n: n, side: side,
      names: ["A": online.sideName("A"), "B": online.sideName("B")],
      of: sr?.of ?? 1, game: sr?.game)
  }

  func endOnlineGame(winner: String) {
    guard let online, !online.observing, let n = online.controller.matchNumber,
      online.controller.playingSide != nil
    else { return }
    OnlineGames.ended(code: online.link.code, n: n, winner: winner)
  }
}

/// A game's replay shown in the app: the web's own, in a Safari sheet (WebReplaySheet).
struct WebReplay: Identifiable {
  let url: URL
  var id: String { url.absoluteString }
}

extension GameModel {
  /// A link that names one game (`/p/<code>#<n>`, opened from Messages or Your online
  /// games): that game's replay, not a join of the pitch.
  func openGame(code: String, n: Int) {
    webReplay = WebReplay(url: PitchLink.replayURL(code: code, n: n))
  }
}

/// The web's replay of one game in SFSafariViewController: the app has no replay viewer
/// of its own (the owner, 2026-12-04).
struct WebReplaySheet: UIViewControllerRepresentable {
  let url: URL
  func makeUIViewController(context: Context) -> SFSafariViewController {
    let config = SFSafariViewController.Configuration()
    config.entersReaderIfAvailable = false
    let vc = SFSafariViewController(url: url, configuration: config)
    vc.dismissButtonStyle = .close
    return vc
  }
  func updateUIViewController(_ vc: SFSafariViewController, context: Context) {}
}
