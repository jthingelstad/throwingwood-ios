import KubbPitch
import KubbRenderer
import SwiftUI

// Accounts on the Apple TV (Throwing Wood 3.0; Jamie, 2026-12-10: "bring accounts to Apple
// TV which we should do"): a code on the TV confirmed from a phone (the web's /tv/ page,
// backend/api/API.md "Signing in a TV"), so a signed-in TV can host its owner's pitches.
// The TV only: an iPad's pitch display is the iPad app's, which signs in its own way.
// docs/TVOS.md "Signing in".

/// The TV's account: who it is signed in as, the sign-in card's model while it is open,
/// and the owner's pitches. Its session is the Keychain's, like the iPhone's.
@MainActor @Observable final class DisplayAccount {
  private(set) var account: Account?
  private(set) var signIn: TVSignInModel?
  private(set) var pitches: [PitchRecord] = []
  enum PitchesState: Equatable { case looking, shown, failed }
  private(set) var pitchesState = PitchesState.looking
  @ObservationIgnored let api: AccountAPI

  init(appVersion: String) {
    api = AccountAPI(base: PitchEndpoints.api, appVersion: appVersion, session: KeychainAccountSession.shared)
    // the session ended elsewhere (one sign-in at a time: another TV signed in): signed out
    api.onSignedOut = { [weak self] in
      self?.account = nil
      self?.pitches = []
    }
  }

  var signedIn: Bool { account != nil }

  /// Who the kept session is (asks nothing without one).
  func refresh() async {
    guard api.holdsSession else {
      account = nil
      return
    }
    if let a = try? await api.me() { account = a } else if !api.holdsSession { account = nil }
  }

  /// SIGN IN THIS TV: a code, polled until a phone confirms it.
  func beginSignIn() {
    let model = TVSignInModel(api: api)
    signIn = model
    model.begin()
  }
  #if DEBUG
    func reviewSignIn(_ model: TVSignInModel) { signIn = model }
  #endif
  /// A fresh code once the last one ran out.
  func newCode() { signIn?.begin() }
  /// The card closed; a confirmed sign-in is the account now.
  func endSignIn() {
    if case .signedIn(let a)? = signIn?.stage { account = a }
    signIn?.stop()
    signIn = nil
  }
  /// Seen from the card: signed in while it shows.
  func takeSignIn() {
    if case .signedIn(let a)? = signIn?.stage { account = a }
  }

  /// SIGN OUT: this TV only; the session goes whatever the api says.
  func signOut() async {
    try? await api.signOut()
    account = nil
    pitches = []
  }

  /// The pitches this account made and that have not faded, for YOUR PITCHES.
  func loadPitches() async {
    pitchesState = .looking
    do {
      pitches = try await api.accountPitches().filter { $0.mine && $0.faded == nil && !$0.quick }
      pitchesState = .shown
    } catch {
      if !api.holdsSession { account = nil }
      pitchesState = .failed
    }
  }
}

/// The sign-in card (SETTINGS, SIGN IN THIS TV): the QR code of /tv/#<code>, the address
/// to type and the code in two fours, until a phone confirms it; then who this TV is.
struct TVSignInCard: View {
  let account: DisplayAccount
  let close: () -> Void
  @FocusState private var focused: Bool
  var body: some View {
    ZStack {
      Color.displayInk.opacity(0.5).ignoresSafeArea()
      DisplayPlate {
        VStack(alignment: .leading, spacing: 22) {
          Text(TVSignInWords.title).font(bigDisplay(64)).foregroundStyle(Color.displayInk)
          content
          HStack(spacing: 24) {
            if account.signIn?.stage == .expired {
              DisplayButton(title: TVSignInWords.newCode, go: true) { account.newCode() }
                .accessibilityIdentifier("tv-signin-new")
            }
            DisplayButton(title: TVSignInWords.close, go: account.signIn?.stage != .expired, action: close)
              .focused($focused)
              .accessibilityIdentifier("tv-signin-close")
          }
        }
        .frame(width: 1100, alignment: .leading)
      }
    }
    .onAppear { focused = true }
    .onRemoteExit(close)
    .onChange(of: account.signIn?.stage) { _, _ in account.takeSignIn() }
  }

  @ViewBuilder private var content: some View {
    switch account.signIn?.stage {
    case .showing(let code)?:
      HStack(alignment: .top, spacing: 40) {
        QRCode(text: PitchEndpoints.tvSignIn(code.code).absoluteString).frame(width: 300, height: 300)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 16) {
          line(TVSignInWords.how)
          Text(PitchEndpoints.shownTvSignIn).font(bigText(32, .bold)).foregroundStyle(Color.displayInk)
          line(TVSignInWords.thenConfirm)
          Text(code.shown).font(bigDisplay(96)).foregroundStyle(Color.displayInk)
            .accessibilityLabel(code.code.map(String.init).joined(separator: " "))
            .accessibilityIdentifier("tv-signin-code")
        }
      }
    case .expired?: line(TVSignInWords.expired)
    case .failed(let said)?: line(said)
    case .signedIn(let a)?: line(TVSignInWords.signedIn(a.card?.name)).accessibilityIdentifier("tv-signin-done")
    case .asking?, nil: line(TVSignInWords.asking)
    }
  }
  private func line(_ text: String) -> some View {
    Text(text).font(bigText(28)).foregroundStyle(Color.displayInk).fixedSize(horizontal: false, vertical: true)
  }
}

/// YOUR PITCHES (signed in): the lasting pitches this account made, each a row; SELECT
/// hosts it on this TV (its PIN carried, the owner's).
struct TVYourPitchesCard: View {
  let account: DisplayAccount
  let host: (PitchRecord) -> Void
  let close: () -> Void
  @FocusState private var focused: String?
  var body: some View {
    ZStack {
      Color.displayInk.opacity(0.5).ignoresSafeArea()
      DisplayPlate {
        VStack(alignment: .leading, spacing: 18) {
          Text(TVSignInWords.yourPitches.capitalized).font(bigDisplay(64)).foregroundStyle(Color.displayInk)
          if account.pitches.isEmpty {
            Text(
              account.pitchesState == .looking
                ? TVSignInWords.loading : account.pitchesState == .failed ? TVSignInWords.failedPitches : TVSignInWords.noPitches
            )
            .font(bigText(28)).foregroundStyle(Color.displayInk).fixedSize(horizontal: false, vertical: true)
          }
          ForEach(account.pitches.prefix(6)) { p in
            DisplayButton(title: p.name ?? p.code, line: SceneID.entry(p.scene).name, wide: true) { host(p) }
              .focused($focused, equals: p.code)
              .accessibilityIdentifier("tv-pitch-\(p.code)")
          }
          DisplayButton(title: TVSignInWords.close, action: close)
            .focused($focused, equals: "close")
            .accessibilityIdentifier("tv-pitches-close")
        }
        .frame(width: 1000, alignment: .leading)
      }
    }
    .task {
      await account.loadPitches()
      focused = account.pitches.first?.code ?? "close"
    }
    .onAppear { focused = "close" }
    .onRemoteExit(close)
  }
}
