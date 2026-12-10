import KubbPitch
import Observation
import SwiftUI
import UIKit
import UserNotifications

// Watch a pitch's alerts on an iPhone or iPad (Throwing Wood 2.1; KubbPitch Watch.swift,
// the web's backend/api/API.md "Watch a pitch"). Permission is asked after a signed-in
// player's first online match that is not on a house pitch, on FOLLOW in the alerts ask
// (`alertsAskDue`, MatchCards), or on the first tap of FOLLOW on a pitch, never at launch. Once it is given, the device's APNs token goes to the
// signed-in account (`PUT account/device`), again at each launch while signed in (a token
// can change), and is taken off it before signing out (`DELETE account/device`). An alert
// carries its pitch's code: tapping it opens that pitch, as its link does.

@MainActor @Observable final class PushAlerts: NSObject {
  static let shared = PushAlerts()

  /// The app's account (GameModel.account), set when the model is made.
  @ObservationIgnored weak var account: AccountStore?
  /// Opens a pitch by its code (GameModel.join with its link), set when the model is made.
  @ObservationIgnored var open: ((String) -> Void)?
  /// The pitch the screen shows now: its alert is not shown while it is on the screen.
  @ObservationIgnored var showing: (() -> String?)?
  /// A pitch an alert was tapped for before the model could open it.
  @ObservationIgnored private var waiting: String?
  /// Whether the player said no to alerts (or turned them off in Settings).
  private(set) var refused = false

  /// The token as the api takes it, kept so it can be taken off the account at sign-out.
  private static let tokenKey = "push.token"
  private(set) var token: String? {
    get { UserDefaults.standard.string(forKey: Self.tokenKey) }
    set { UserDefaults.standard.set(newValue, forKey: Self.tokenKey) }
  }
  /// The account the token was last given to, so a launch does not send it again.
  private static let sentKey = "push.sentTo"

  /// The app launched (AppDelegate): alerts come through here.
  func launched() {
    UNUserNotificationCenter.current().delegate = self
  }

  /// The model is ready: open a pitch an alert was tapped for, and while signed in with
  /// alerts allowed, ask for the token again (it is sent when it comes).
  func ready() {
    if let code = waiting {
      waiting = nil
      open?(code)
    }
    Task { await refresh() }
  }

  /// The first tap of WATCH: asks for permission when it has never been asked. True when
  /// alerts are allowed (the token is asked for then).
  @discardableResult func ask() async -> Bool {
    let center = UNUserNotificationCenter.current()
    var status = await center.notificationSettings().authorizationStatus
    if status == .notDetermined {
      _ = try? await center.requestAuthorization(options: [.alert, .sound])
      status = await center.notificationSettings().authorizationStatus
    }
    let allowed = Self.allows(status)
    refused = !allowed
    if allowed { UIApplication.shared.registerForRemoteNotifications() }
    return allowed
  }

  /// Signed in with alerts allowed: ask for the token (sent when it comes).
  func refresh() async {
    guard account?.account != nil else { return }
    let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    refused = status == .denied
    if Self.allows(status) { UIApplication.shared.registerForRemoteNotifications() }
  }

  static func allows(_ status: UNAuthorizationStatus) -> Bool {
    status == .authorized || status == .provisional || status == .ephemeral
  }

  /// APNs gave the device its token: to the signed-in account, unless it has it already.
  func registered(_ data: Data) {
    let hex = PushToken.hex(data)
    let changed = token != hex
    token = hex
    guard let store = account, let id = store.account?.id else { return }
    let sent = UserDefaults.standard.string(forKey: Self.sentKey)
    guard changed || sent != "\(id) \(hex)" else { return }
    Task {
      do {
        try await WatchCalls(send: store.api.sendCall).register(token: hex, sandbox: Self.sandbox)
        UserDefaults.standard.set("\(id) \(hex)", forKey: Self.sentKey)
      } catch {
        // sent again at the next launch
      }
    }
  }

  /// Before signing out or deleting the account (AccountStore.willSignOut): the token off
  /// the account, so a signed-out device is told nothing more.
  func signingOut() async {
    guard let token, let store = account, store.account != nil else { return }
    try? await WatchCalls(send: store.api.sendCall).forget(token: token)
    UserDefaults.standard.removeObject(forKey: Self.sentKey)
  }

  /// Whether this build's signature uses Apple's development push server (a build Xcode
  /// signed); TestFlight and the App Store use production.
  static let sandbox: Bool = {
    let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
    return PushToken.sandbox(profile: url.flatMap { try? Data(contentsOf: $0) })
  }()

  /// An alert was tapped.
  func tapped(_ code: String) {
    if let open { open(code) } else { waiting = code }
  }
}

extension PushAlerts: UNUserNotificationCenterDelegate {
  /// An alert while the app is open: shown, unless it is about the pitch on the screen.
  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification
  ) async -> UNNotificationPresentationOptions {
    let code = PushToken.pitch(notification.request.content.userInfo)
    return await MainActor.run {
      code != nil && code == showing?() ? [] : [.banner, .list, .sound]
    }
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
  ) async {
    guard response.actionIdentifier == UNNotificationDefaultActionIdentifier,
      let code = PushToken.pitch(response.notification.request.content.userInfo)
    else { return }
    await MainActor.run { tapped(code) }
  }
}

/// The app's delegate, for what SwiftUI does not pass on: the APNs token.
final class AppDelegate: NSObject, UIApplicationDelegate {
  func application(
    _ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    MainActor.assumeIsolated { PushAlerts.shared.launched() }
    return true
  }
  func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
    MainActor.assumeIsolated { PushAlerts.shared.registered(token) }
  }
  func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {}
}

extension GameModel {
  /// Alerts open their pitch here, once the model is made (GameView's first appearance).
  func connectAlerts() {
    let alerts = PushAlerts.shared
    guard alerts.account == nil else { return }
    alerts.account = account
    alerts.open = { [weak self] code in self?.join(PitchEndpoints.link(code).absoluteString) }
    alerts.showing = { [weak self] in self?.online?.link.code }
    account.willSignOut.append { await PushAlerts.shared.signingOut() }
    account.didSignIn.append { _ in Task { await PushAlerts.shared.refresh() } }
    alerts.ready()
  }
}

/// FOLLOW, and FOLLOWING ✓ once followed (the web's src/ui/pitch-place.js; "follow" for
/// alerts since 2.1.2, Jamie, 2026-12-09: "watch" means watching live), with the note
/// under it. Signed in; signed out, "Sign in to follow this pitch." The first tap asks for
/// alerts; a player who says no still follows, and is told alerts are off.
struct WatchPitchButton: View {
  @Bindable var model: GameModel
  let code: String
  @State private var watching = false
  @State private var busy = false
  @State private var said: String?

  var body: some View {
    if model.account.account != nil {
      VStack(alignment: .leading, spacing: 6) {
        Button(action: toggle) {
          Text(watching ? "\(WatchWords.watchingPitch) ✓" : WatchWords.watchPitch).frame(maxWidth: .infinity)
        }
        .buttonStyle(WoodButton()).disabled(busy)
        .accessibilityAddTraits(watching ? .isSelected : [])
        .accessibilityLabel(watching ? WatchWords.unfollowPitch : WatchWords.watchPitch)
        Text(said ?? WatchWords.note(device: Self.device)).helperText()
      }
      .task(id: code) { await load() }
    } else if model.account.isOn {
      Text(WatchWords.followSignedOut).helperText()
    }
  }

  static var device: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }

  private func load() async {
    guard let list = try? await WatchCalls(send: model.account.api.sendCall).watching() else { return }
    watching = list.contains { $0.code == code }
  }

  private func toggle() {
    busy = true
    said = nil
    Task {
      defer { busy = false }
      let calls = WatchCalls(send: model.account.api.sendCall)
      do {
        if watching {
          try await calls.unwatch(code)
          watching = false
        } else {
          try await calls.watch(code)
          watching = true
          if !(await PushAlerts.shared.ask()) { said = WatchWords.alertsOff(device: Self.device) }
        }
      } catch {
        said = WatchWords.refusal((error as? PitchError)?.code ?? "closed")
      }
    }
  }
}

/// "Pitches you follow" (the web's src/ui/playing-now.js): each followed pitch with OPEN
/// and UNFOLLOW. Signed in only.
struct WatchingSection: View {
  @Bindable var model: GameModel
  @State private var list: [WatchedPitch]?
  @State private var said: String?

  var body: some View {
    if model.account.account != nil {
      VStack(alignment: .leading, spacing: 8) {
        Text(WatchWords.watchingTitle).labelStyle()
        Text(WatchWords.watchingNote(device: WatchPitchButton.device)).helperText()
        ForEach(list ?? []) { w in
          HStack(spacing: 12) {
            Text(w.name ?? WatchWords.aPitch).font(bodyFont(17, .bold)).lineLimit(2)
              .frame(maxWidth: .infinity, alignment: .leading)
            Button { stop(w.code) } label: { Text(WatchWords.unwatch) }.buttonStyle(WoodButton())
            Button { model.join(PitchEndpoints.link(w.code).absoluteString) } label: { Text(WatchWords.open) }
              .buttonStyle(WoodButton())
          }
        }
        if let said { Text(said).helperText() } else if list?.isEmpty == true { Text(WatchWords.watchingNone).helperText() }
      }
      .task { await load() }
    }
  }

  private func load() async {
    do {
      list = try await WatchCalls(send: model.account.api.sendCall).watching()
      said = nil
    } catch {
      said = WatchWords.offline
    }
  }

  private func stop(_ code: String) {
    Task {
      do {
        try await WatchCalls(send: model.account.api.sendCall).unwatch(code)
        list?.removeAll { $0.code == code }
      } catch {
        said = WatchWords.refusal((error as? PitchError)?.code ?? "closed")
      }
    }
  }
}
