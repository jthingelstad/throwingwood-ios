import KubbPitch
import KubbRenderer
import SwiftUI
import UIKit

// Home (the owner, 2026-11-27: "The first screen for the iOS app needs to pull people in
// more ... this screen lacks the finesse and polish of the rest of the app."): a real
// match plays behind it (HomeMatch, the computer against the computer in the Park scene),
// and the controls sit on their own grounds over it, never as words on the grass. The
// title is a plate across the top like a match's header, a quiet settings gear in its top
// right corner; the ways to play are one card at the foot, go last; the
// version is that card's foot line. docs/RENDER.md "Home".

/// Home: the masthead at the top and the play card at the foot, the match between them.
/// Upright the card is two plain buttons over the go button; on a wide screen (a phone on
/// its side, an iPad window that is not tall) its three buttons are one row, go last.
/// Where the text is too large for that, the card stacks, and the screen scrolls.
struct HomeCard: View {
  let model: GameModel
  @Environment(\.screenGeometry) private var screen
  @Environment(\.dynamicTypeSize) private var type
  var body: some View {
    let wide = screen.wide
    if screen.columns && !type.isAccessibilitySize {
      spread
    } else {
      ViewThatFits(in: .vertical) {
        layout(wide: wide)
        ScrollView {
          layout(wide: wide, scrolls: true)
        }
        .scrollBounceBehavior(.basedOnSize)
      }
      .accessibilityElement(children: .contain)
    }
  }

  /// The home in a window at least 1100 by 600 (2.1.2, the Desktop board's home; the
  /// web's `.home-foot` grid): the masthead a bar across the top (`WideColumns.homeWidth`
  /// at most), and at the foot the play card (PRACTICE, PLAY A BOT, the version) and Play
  /// online (START A PITCH, JOIN WITH A CODE, YOUR ONLINE GAMES, Playing now) side by
  /// side, their feet in line, nothing behind a tap: no PLAY ONLINE and no BACK. Play
  /// online scrolls on its own, at most the window less 220 pt; YOUR ONLINE GAMES takes
  /// its place (`.onlineGames`).
  private var spread: some View {
    let width = WideColumns.cardWidth(size: screen.size, safe: screen.safe, cap: WideColumns.homeWidth, side: HomeLayout.side)
    let cols = WideColumns.columns(inner: width, split: .home)
    return VStack(spacing: 0) {
      HomeMasthead(model: model, wide: true)
        .frame(width: width)
      Spacer(minLength: HomeLayout.gap)
      HStack(alignment: .bottom, spacing: WideColumns.Split.home.gap) {
        HomePlay(model: model, wide: false, spread: true).frame(width: cols.main)
        HomeOnline(model: model)
          .frame(width: cols.side)
          .frame(maxHeight: max(0, screen.size.height - HomeLayout.onlineRoom))
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(width: width)
    }
    .padding(.top, WideLayout.edge)
    .padding(.bottom, HomeLayout.bottom)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityElement(children: .contain)
  }

  /// The width the masthead and the card share: the screen's less its margins upright on
  /// a phone; on an iPad upright `HomeLayout.width`, on a wide screen `HomeLayout.wideWidth`.
  /// Both are centred on one axis with the same edges, in every layout, so the two plates
  /// read as one arrangement (the coordinator's review of PR 64: on its side the masthead
  /// at the left and the card centred shared no edge and no axis).
  private func layout(wide: Bool, scrolls: Bool = false) -> some View {
    let phone = UIDevice.current.userInterfaceIdiom == .phone
    let width: CGFloat? = wide ? HomeLayout.wideWidth : (phone ? nil : HomeLayout.width)
    return VStack(spacing: 0) {
      HomeMasthead(model: model, wide: wide)
        .frame(maxWidth: width)
        .frame(maxWidth: .infinity)
      Spacer(minLength: HomeLayout.gap)
      HomePlay(model: model, wide: wide && !type.isAccessibilitySize)
        .frame(maxWidth: width)
        .frame(maxWidth: .infinity)
    }
    .padding(.horizontal, HomeLayout.side)
    .padding(.top, wide ? WideLayout.edge : HomeLayout.top)
    .padding(.bottom, HomeLayout.bottom)
    .frame(maxWidth: .infinity, maxHeight: scrolls ? nil : .infinity)
  }
}

/// Home's numbers, in one place.
enum HomeLayout {
  /// pt from the screen's sides (the match header's 14; the cards' 16).
  static let side: CGFloat = 14
  /// pt under the safe top upright (on a wide screen `WideLayout.edge`, as the header).
  static let top: CGFloat = 8
  /// pt over the safe bottom.
  static let bottom: CGFloat = 10
  /// The least room between the masthead and the card (where the screen is short).
  static let gap: CGFloat = 16
  /// The masthead and the card on an iPad held upright.
  static let width: CGFloat = 520
  /// The masthead and the card on a wide screen (the card's one row).
  static let wideWidth: CGFloat = 600
  /// What a window at least 1100 by 600 keeps clear of Play online's height (the web's
  /// `max-height: calc(100dvh - 220px)`): the masthead and the margins.
  static let onlineRoom: CGFloat = 220
}

/// The masthead: KUBB over THROWING WOOD on the header's plate, the sign-in state
/// (`HomeAccountChip`, 2.1) and the settings gear in its top right corner: a quiet way to the device's settings, off the way to play (the
/// owner, 2026-11-27: "The settings button is way too prominent and notable in the top.").
struct HomeMasthead: View {
  let model: GameModel
  let wide: Bool
  @Environment(\.dynamicTypeSize) private var typeSize
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      plate
      // one sign-in at a time (API.md): signed out by a sign-in on another device, one
      // plain line until the next sign-in or the account card
      if model.account.endedElsewhere {
        Text(AccountWords.endedElsewhere)
          .font(bodyFont(14, relativeTo: .footnote)).foregroundStyle(Color.woodInk)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, 10).padding(.vertical, 6)
          .background(Color.woodPaper, in: RoundedRectangle(cornerRadius: TW.controlRadius))
          .accessibilityIdentifier("home-signed-out")
      }
    }
  }

  @ViewBuilder private var plate: some View {
    // at the accessibility text sizes, and on an upright phone signed in with a profile,
    // the chip takes a row of its own under the title, so neither SIGN IN, a name of 24
    // letters nor THROWING WOOD is cut short (QA 2026-12-10: the chip truncated)
    if typeSize.isAccessibilitySize || (!wide && model.account.signedIn) {
      VStack(alignment: .leading, spacing: 6) {
        HStack(alignment: .top, spacing: 10) {
          title
          Spacer(minLength: 4)
          HomeSettingsButton(action: model.openSettings)
            .accessibilitySortPriority(0.5)
        }
        HomeAccountChip(model: model)
          .padding(.bottom, 6)
          .accessibilitySortPriority(0.6)
      }
      .padding(.leading, 10)
      .modifier(Plate(fill: .woodBaton, inset: 6))
    } else {
      row
    }
  }

  private var row: some View {
    HStack(alignment: .top, spacing: 10) {
      title
      Spacer(minLength: 4)
      // signed in or not, on home itself (Jamie, 2026-12-09), while accounts are on
      HomeAccountChip(model: model)
        .padding(.top, wide ? 0 : 4)
        .accessibilitySortPriority(0.6)
      HomeSettingsButton(action: model.openSettings)
        .accessibilitySortPriority(0.5)
    }
    .padding(.leading, 10)
    .modifier(Plate(fill: .woodBaton, inset: 6))
  }

  private var title: some View {
    VStack(alignment: .leading, spacing: wide ? -3 : -5) {
      Text("KUBB").font(displayFont(wide ? 38 : 50, relativeTo: .largeTitle))
      Text("THROWING WOOD").font(displayFont(wide ? 17 : 21, relativeTo: .title3))
    }
    .foregroundStyle(Color.woodInk)
    .lineLimit(1).minimumScaleFactor(0.6)
    .padding(.vertical, wide ? 2 : 4)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Kubb: Throwing Wood")
    .accessibilityAddTraits(.isHeader)
    .accessibilitySortPriority(4)
  }
}

/// Settings in the masthead's top right corner: the gear alone, in the skin's muted
/// colour (7:1 or better on the masthead's baton plate, `SceneSkin.textPairs`), with no
/// word, border, plate or shadow; the whole 48 pt square is its touch target, read
/// "Settings".
struct HomeSettingsButton: View {
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      Image(systemName: "gearshape.fill")
        .font(.system(size: 20, weight: .semibold))
        .foregroundStyle(Color.woodMuted)
        .frame(width: TW.touch, height: TW.touch)
        .contentShape(Rectangle())
    }
    .buttonStyle(HeaderPress())
    .accessibilityLabel("Settings")
    .accessibilityHint("Your name, sound, haptics, the meter and the app icon")
  }
  private struct HeaderPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
      configuration.label.opacity(configuration.isPressed ? 0.7 : 1)
    }
  }
}

/// The ways to play on one card at the foot (the 1.0 system: paper, a 3 pt ink line,
/// radius 8, the 5 pt hard shadow): PLAY ONLINE and PRACTICE plain, PLAY A BOT the
/// screen's one go button, last (upright the row under the other two; wide, the row's
/// right end). There is no KID MODE (Jamie, 2026-12-09: Kid mode is gone from Throwing
/// Wood). The version (`VersionLabel`) is its foot line. VoiceOver reads the title, the
/// go button, PLAY ONLINE, PRACTICE, Settings, then the version (the priorities are all
/// in HomeCard's one container).
struct HomePlay: View {
  let model: GameModel
  let wide: Bool
  /// The wide home's left card (a window at least 1100 by 600): Play online stands
  /// beside it, so no PLAY ONLINE; PRACTICE over PLAY A BOT, go last.
  var spread = false
  @Environment(\.dynamicTypeSize) private var type
  var body: some View {
    VStack(spacing: 12) {
      // a newer version is in the App Store: one quiet line, never in the way of play
      if model.update == .available {
        HomeUpdateLine(model: model).accessibilitySortPriority(2.5)
      }
      // a line from versions.json, plain text, in the same quiet place (under the update
      // line, never over it), until the player closes it
      if let text = model.announcement {
        HomeAnnouncementLine(model: model, text: text).accessibilitySortPriority(2.4)
      }
      if spread {
        VStack(spacing: 12) {
          practice
          computer
        }
      } else if wide {
        // the two plain buttons as wide as their words, the go button the rest
        HStack(spacing: 12) {
          online.fixedSize(horizontal: true, vertical: false)
          practice.fixedSize(horizontal: true, vertical: false)
          computer
        }
      } else if type.isAccessibilitySize {
        VStack(spacing: 12) {
          online
          practice
          computer
        }
      } else {
        VStack(spacing: 12) {
          HStack(spacing: 12) {
            online
            practice
          }
          computer
        }
      }
      if let label = model.pitch?.versionLabel {
        Text("Throwing Wood \(label.text)")
          .font(bodyFont(14, relativeTo: .footnote)).foregroundStyle(Color.woodMuted)
          .lineLimit(1).minimumScaleFactor(0.8)
          .accessibilitySortPriority(-1)
      }
    }
    .padding(.horizontal, 14).padding(.top, 14).padding(.bottom, 10)
    .modifier(CardFace())
  }

  private var computer: some View {
    Button(action: model.solo) {
      Text("PLAY A BOT").frame(maxWidth: .infinity)
    }
    .buttonStyle(WoodButton(accent: true))
    .accessibilitySortPriority(3)
  }
  private var online: some View {
    Button {
      model.screen = .onlineEntry
    } label: {
      Text("PLAY ONLINE").frame(maxWidth: .infinity)
    }
    .buttonStyle(WoodButton(side: 10))
    .accessibilitySortPriority(2)
  }
  private var practice: some View {
    Button(action: model.openPractice) {
      Text("PRACTICE").frame(maxWidth: .infinity)
    }
    .buttonStyle(WoodButton(side: 10))
    .accessibilitySortPriority(1)
  }
}

/// Play online on the wide home (a window at least 1100 by 600; the web's `.home-online`
/// beside `.home-main`): its own card, scrolling on its own; YOUR ONLINE GAMES takes its
/// place with BACK, and a build too old to play online says why with UPDATE.
struct HomeOnline: View {
  let model: GameModel
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      ColumnScroll {
        if model.screen == .onlineGames {
          YourGamesSection(model: model)
        } else if model.update.blocksOnline {
          UpdateOnlineRows()
        } else {
          OnlineEntryRows(model: model)
        }
      }
      if model.screen == .onlineGames {
        ButtonRow {
          EmptyView()
        } trailing: {
          Button("BACK") { model.screen = .home }.buttonStyle(WoodButton())
        }
      } else if model.update.blocksOnline {
        ButtonRow {
          EmptyView()
        } trailing: {
          UpdateButton(model: model, accent: true)
        }
      }
    }
    .padding(.horizontal, 14).padding(.top, 14).padding(.bottom, 10)
    .modifier(CardFace())
    .accessibilitySortPriority(-0.5)
  }
}

// MARK: - The match behind it

/// The home match drawn behind home (HomeMatch): its own view and display link, so the
/// pitch board under it is left alone. Nothing until the first throw has come (the still
/// pitch under it shows), and nothing for VoiceOver or touch.
struct HomeBackdrop: UIViewRepresentable {
  let match: HomeMatch
  func makeUIView(context: Context) -> HomeBackdropView { HomeBackdropView(match: match) }
  func updateUIView(_ view: HomeBackdropView, context: Context) {}
  static func dismantleUIView(_ view: HomeBackdropView, coordinator: ()) { view.stop() }
}

@MainActor final class HomeBackdropView: UIView {
  let match: HomeMatch
  private var link: CADisplayLink?
  private var previous: CFTimeInterval?
  #if targetEnvironment(simulator)
    /// The review picture: one moment of a match of a fixed seed, held still.
    private let review = ProcessInfo.processInfo.environment["MATCH_REVIEW"] == "home"
    private var posed = false
    /// HOME_TIMING: the main thread's cost of the home match, logged every 600 frames.
    private var timing = ProcessInfo.processInfo.environment["HOME_TIMING"] != nil ? HomeTiming() : nil
  #endif

  init(match: HomeMatch) {
    self.match = match
    super.init(frame: .zero)
    isOpaque = false
    backgroundColor = .clear
    contentMode = .redraw
    isUserInteractionEnabled = false
    accessibilityElementsHidden = true
  }
  required init?(coder: NSCoder) { nil }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if let window {
      // the board's backing: at most 2x, scaled up on a 3x screen
      contentScaleFactor = min(window.traitCollection.displayScale, 2)
      start()
    } else {
      stop()
    }
  }

  private func start() {
    guard link == nil else { return }
    let link = CADisplayLink(target: self, selector: #selector(frame(_:)))
    // the match reads well at 60 a second; a ProMotion screen's 120 would only cost battery
    link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
    link.add(to: .main, forMode: .common)
    self.link = link
  }
  func stop() {
    link?.invalidate()
    link = nil
    previous = nil
  }

  @objc private func frame(_ link: CADisplayLink) {
    let now = link.targetTimestamp
    let dt = previous.map { now - $0 } ?? (now - link.timestamp)
    previous = now
    #if targetEnvironment(simulator)
      if review {
        poseForReview()
        return
      }
    #endif
    #if targetEnvironment(simulator)
      let t0 = CACurrentMediaTime()
      defer { timing?.tick(CACurrentMediaTime() - t0, dt: dt) }
    #endif
    if match.tick(dt) { setNeedsDisplay() }
  }

  #if targetEnvironment(simulator)
    /// Once the screen has its size and has turned: the match played headless to its
    /// moment (HOME_THROW, the throw shown, and HOME_AT, how far through its flight), drawn
    /// once, and the review tool told.
    private func poseForReview() {
      guard !posed, !bounds.isEmpty, ReviewOrientation.settled(bounds.size), match.state == .on else { return }
      posed = true
      let env = ProcessInfo.processInfo.environment
      let n = Int(env["HOME_THROW"] ?? "") ?? HomeReview.throwShown
      let at = Double(env["HOME_AT"] ?? "") ?? HomeReview.at
      match.play(toThrow: n, at: at)
      setNeedsDisplay()
      link?.isPaused = true
      DispatchQueue.main.async {
        try? Data("home".utf8).write(to: URL.temporaryDirectory.appending(path: "review-ready"), options: .atomic)
      }
    }
  #endif

  override func draw(_ rect: CGRect) {
    guard let ctx = UIGraphicsGetCurrentContext() else { return }
    #if targetEnvironment(simulator)
      let t0 = CACurrentMediaTime()
      defer { timing?.draw(CACurrentMediaTime() - t0) }
    #endif
    match.draw(in: ctx, size: bounds.size)
  }
}

#if targetEnvironment(simulator)
  /// The home match's main-thread cost on the simulator (HOME_TIMING): each frame's tick
  /// and draw in ms, and frames longer than 1.5 of the display's.
  struct HomeTiming {
    private var ticks: [Double] = [], draws: [Double] = [], late = 0
    mutating func tick(_ s: Double, dt: Double) {
      ticks.append(s * 1000)
      if dt > 1.5 / 60 { late += 1 }
      guard ticks.count >= 600 else { return }
      func mean(_ a: [Double]) -> Double { a.isEmpty ? 0 : a.reduce(0, +) / Double(a.count) }
      func p95(_ a: [Double]) -> Double { a.isEmpty ? 0 : a.sorted()[Int(Double(a.count - 1) * 0.95)] }
      print(String(format: "home timing: tick %.3f ms (p95 %.3f), draw %.2f ms (p95 %.2f) over %d draws, %d late frames of 600",
        mean(ticks), p95(ticks), mean(draws), p95(draws), draws.count, late))
      ticks = []
      draws = []
      late = 0
    }
    mutating func draw(_ s: Double) { draws.append(s * 1000) }
  }
#endif

/// The review pictures' home match: its seed and the moment shown.
enum HomeReview {
  static let seed = 7
  static let throwShown = 3
  static let at = 0.15
}
