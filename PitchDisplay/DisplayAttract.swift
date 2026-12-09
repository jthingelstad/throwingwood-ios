import KubbPitch
import KubbRenderer
import SwiftUI
import UIKit

// Attract mode (docs/TVOS.md "Attract mode"): the start screen over a match of the computer
// against the computer, the menu fading to a screensaver after a while with nobody at the
// remote, and the screensaver's QR code for anyone in the room to scan and play.

@MainActor enum KioskWords {
  static let playNow = "Play now"
  static let name = "Kubb: Throwing Wood"
  static let stayOn = "STAY ON AS A KIOSK"
  static let stayOnLine = "On: the \(DisplayDevice.word) never sleeps on this screen, and anyone can scan its code and play."
  static let sound = "SCREENSAVER SOUND"
  static let on = "ON", off = "OFF", quiet = "QUIET"
  static let pickTeam = "Pick a team on your phone. The match starts by itself."
  static let waitAway = "Waiting for everyone on a team to come back."
  static let starting = "Starting the match…"
  static func startsIn(_ n: Int) -> String { "The match starts in \(n)" }
  static let startNow = "Press START MATCH to start it now."
  /// "1:45", "0:09".
  static func clock(_ s: Int) -> String { String(format: "%d:%02d", s / 60, s % 60) }
  static func backIn(_ s: Int) -> String { "Back to the screensaver in \(clock(s))." }
  static func emptyMatch(_ s: Int) -> String { "Everyone has left. Back to the screensaver in \(clock(s))." }
}

/// The start screen: the attract match full screen, the menu over it until it fades, then
/// the screensaver's few words and its cover, which takes the remote's first press.
struct DisplayAttract: View {
  @Bindable var model: DisplayModel
  @Environment(\.accessibilityReduceMotion) private var reduced
  var body: some View {
    ZStack {
      DisplayAttractBoard(model: model).ignoresSafeArea()
      // the menu's dim: the pitch stays the picture, the menu reads over it
      Color(SceneSkin.day.ink).opacity(model.menuShown ? 0.28 : 0).ignoresSafeArea()
        .allowsHitTesting(false)
      DisplayScreensaver(model: model)
        .displayScaled()
        .opacity(model.menuShown ? 0 : 1)
        .accessibilityHidden(model.menuShown)
      DisplayStart(model: model)
        .displayScaled()
        .opacity(model.menuShown ? 1 : 0)
        .disabled(!model.menuShown)
        .accessibilityHidden(!model.menuShown)
      if !model.menuShown { DisplayWakeCover(model: model) }
      if DisplayModel.probing {
        Text(model.attractProbe).font(bigText(14)).opacity(0.01)
          .accessibilityIdentifier("attract-probe").accessibilityLabel(model.attractProbe)
      }
    }
    // Reduce Motion: the menu goes and comes back with no fade
    .animation(reduced ? nil : .easeInOut(duration: KioskTune.fade), value: model.menuShown)
    .background(RemoteActivity(model: model))
  }
}

/// The start menu over the attract match: two things, big, and the kiosk's two settings.
struct DisplayStart: View {
  @Bindable var model: DisplayModel
  @FocusState private var hostFocused: Bool
  var body: some View {
    HStack(alignment: .center, spacing: 70) {
      DisplayPlate {
        VStack(alignment: .leading, spacing: 18) {
          Text("Kubb").font(bigDisplay(56)).foregroundStyle(Color.displayInk)
          Text("Throwing Wood").font(bigDisplay(104)).foregroundStyle(Color.displayInk)
            .lineLimit(1).minimumScaleFactor(0.8)
          Text("Show the match on the \(DisplayDevice.word). Throw with your phone.").font(bigText(30)).foregroundStyle(Color.displayInk)
          #if os(tvOS)
            Text(TVPlayWords.startLine).font(bigText(30)).foregroundStyle(Color.displayInk)
          #endif
          if !model.notice.isEmpty { Text(model.notice).font(bigText(28, .bold)).foregroundStyle(Color.displayInk) }
          #if os(tvOS)
            // versions.json's line, plain text, until this TV closes it
            if let text = model.announcement {
              Text(verbatim: text).font(bigText(28)).foregroundStyle(Color.displayInk)
                .fixedSize(horizontal: false, vertical: true)
              DisplayButton(title: DisplayWords.closeAnnouncement, small: true) { model.closeAnnouncement() }
                .accessibilityIdentifier("close-announcement")
            }
          #endif
        }
        .frame(width: 680, alignment: .leading)
      }
      VStack(alignment: .leading, spacing: 36) {
        DisplayButton(title: DisplayWords.host, line: DisplayWords.hostLine, go: true) { model.host() }
          .focused($hostFocused)
          .remoteDefaultFocus(in: namespace)
        DisplayButton(
          title: model.isOn(.openGames) ? DisplayWords.watch : DisplayWords.watchCode,
          line: model.isOn(.openGames) ? DisplayWords.watchLine : DisplayWords.watchCodeLine
        ) { model.openGames() }
        #if os(tvOS)
          // the TV's own pitch, thrown with the remote (docs/TVOS.md "Playing on the TV"); KID
          // MODE is its own game, never a level (engine 2.1)
          HStack(spacing: 24) {
            DisplayButton(title: TVPlayWords.practice) { model.practice() }
              .accessibilityIdentifier("tv-practice")
            DisplayButton(title: TVPlayWords.playComputer) { model.playComputer() }
              .accessibilityIdentifier("tv-play-computer")
            DisplayButton(title: TVPlayWords.kidMode) { model.kidMode() }
              .accessibilityIdentifier("tv-kid-mode")
          }
          .remoteSection()
        #endif
        if !DisplayDevice.isTV {
          // the iPad's way back to the game (a TV's display is the whole app)
          DisplayButton(title: DisplayWords.home) { model.home() }
            .accessibilityIdentifier("display-home")
        }
        DisplayPlate {
          VStack(alignment: .leading, spacing: 14) {
            setting(KioskWords.stayOn, [("on", KioskWords.on), ("off", KioskWords.off)], model.kioskOn ? "on" : "off") {
              model.kioskOn = $0 == "on"
            }
            Text(KioskWords.stayOnLine).font(bigText(22)).foregroundStyle(Color.displayInk)
              .fixedSize(horizontal: false, vertical: true)
            setting(KioskWords.sound, [("quiet", KioskWords.quiet), ("off", KioskWords.off)], model.attractSound ? "quiet" : "off") {
              model.attractSound = $0 == "quiet"
            }
            #if os(tvOS)
              setting(TVPlayWords.computer, SeatWords.seatLevels.map { ($0, SeatWords.level($0).uppercased()) }, model.playLevel) {
                model.playLevel = $0
              }
              HStack(spacing: 20) {
                DisplayButton(title: TVPlayWords.calibrate, small: true) { model.calibrate() }
                  .accessibilityIdentifier("tv-check-remote")
                Text(TVLatency.stored.map(TVPlayWords.lagNow) ?? TVPlayWords.lagNever).font(bigText(22))
                  .foregroundStyle(Color.displayInk)
              }
              .remoteSection()
            #endif
          }
        }
      }
      // the TV's row of three (PRACTICE, PLAY THE COMPUTER, KID MODE) needs a little more
      .frame(width: DisplayDevice.isTV ? 880 : 820)
    }
    .padding(70)
    .remoteFocusScope(namespace)
    // back from the screensaver the focus is on START A PITCH, once the menu takes it again
    // (it is off for the remote until then, and the cover goes in the same change)
    .onChange(of: model.menuShown, initial: true) { _, shown in
      guard shown else { return }
      hostFocused = true
      Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(80))
        if model.menuShown { hostFocused = true }
      }
    }
  }
  @Namespace private var namespace

  private static func settingID(_ label: String) -> String {
    switch label {
    case KioskWords.stayOn: "kiosk"
    case KioskWords.sound: "sound"
    default: "level"
    }
  }

  private func setting(
    _ label: String, _ choices: [(String, String)], _ value: String, pick: @escaping (String) -> Void
  ) -> some View {
    HStack(spacing: 16) {
      Text(label).font(bigText(22, .bold)).foregroundStyle(Color.displayInk)
        .frame(width: 330, alignment: .leading)
      ForEach(choices, id: \.0) { choice in
        let on = choice.0 == value
        Button {
          model.remote()
          pick(choice.0)
        } label: { SceneChip(name: choice.1, picked: on) }
          .buttonStyle(BareButton())
          .accessibilityLabel(label.capitalized + ", " + choice.1.lowercased() + (on ? ", selected" : ""))
          .accessibilityIdentifier("setting-\(Self.settingID(label))-\(choice.0)")
      }
    }
    .remoteSection()
  }
}

/// The screensaver: the match, and in its lower left a QR code to play with "Play now"
/// and the link under it, the game's name small in a corner, and nothing else. A replay
/// says so in the corner. The words move a few points every few minutes, on paper rather
/// than white, so a TV left on is spared.
struct DisplayScreensaver: View {
  let model: DisplayModel
  var body: some View {
    let look = model.attractLook
    let paint = DisplayPaint(SceneSkin.of(look), look: look)
    ZStack {
      VStack {
        HStack(alignment: .top) {
          if model.attractReplay != nil {
            Text(DisplayWords.replay).font(bigDisplay(30)).onPitch(paint, shadow: 2).opacity(0.85)
          }
          Spacer()
          Text(KioskWords.name).font(bigDisplay(32)).onPitch(paint, shadow: 2).opacity(0.8)
            .accessibilityIdentifier("screensaver-name")
        }
        Spacer()
        HStack(alignment: .bottom) {
          if let code = model.kioskCode { playNow(code) }
          Spacer()
        }
      }
      .offset(model.drift)
      .padding(.horizontal, 70).padding(.vertical, 56)
    }
  }

  private func playNow(_ code: String) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(KioskWords.playNow).font(bigDisplay(48)).foregroundStyle(Color.displayInk)
      QRCode(text: PitchLink(code)?.url.absoluteString ?? PitchEndpoints.link(code).absoluteString, ground: Color.displayPaper)
        .frame(width: 210, height: 210)
        .accessibilityLabel("Join code for pitch \(code)")
        .accessibilityIdentifier("attract-qr")
      Text(PitchEndpoints.shownLink(code)).font(bigText(22, .semibold)).foregroundStyle(Color.displayInk)
        .accessibilityIdentifier("attract-code").accessibilityLabel(code)
    }
    .padding(18)
    .background(RoundedRectangle(cornerRadius: 12).fill(Color.displayPaper))
    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.displayInk, lineWidth: 4))
    .opacity(0.94)
  }
}

/// The screensaver's cover: the one thing with the focus while the menu is away, so the
/// remote's first press (SELECT, a direction, Play/Pause or Menu) only brings the menu
/// back, and never presses a menu button nobody can see.
struct DisplayWakeCover: View {
  let model: DisplayModel
  @FocusState private var focused: Bool
  var body: some View {
    Button { model.wake() } label: {
      Color.clear.contentShape(Rectangle()).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .buttonStyle(BareButton())
    .focused($focused)
    .onAppear { focused = true }
    .onRemoteMove { model.wake() }
    .onRemotePlayPause { model.wake() }
    .onRemoteExit { model.wake() }
    .ignoresSafeArea()
    .accessibilityLabel("Show the menu")
    .accessibilityIdentifier("screensaver")
  }
}

/// The attract match, full screen, drawn by the kit's renderer as a pitch's match is
/// (DisplayBoardView): a display link moves it on while the start screen shows.
struct DisplayAttractBoard: UIViewRepresentable {
  let model: DisplayModel
  func makeUIView(context: Context) -> DisplayAttractView { DisplayAttractView(model: model) }
  func updateUIView(_ view: DisplayAttractView, context: Context) { view.setNeedsDisplay() }
}

@MainActor final class DisplayAttractView: UIView {
  private let model: DisplayModel
  private lazy var clock = DisplayClock { [weak self] _, dt in self?.step(dt) }

  init(model: DisplayModel) {
    self.model = model
    super.init(frame: .zero)
    isOpaque = true
    backgroundColor = UIColor(Color(SceneSkin.day.field))
    contentMode = .redraw
    contentScaleFactor = DisplayBoardView.scale(nil)
    isUserInteractionEnabled = false
  }
  required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    contentScaleFactor = DisplayBoardView.scale(window)
    clock.setAttached(window != nil)
  }

  private func step(_ dt: CFTimeInterval) {
    if model.attractFrame(dt) { setNeedsDisplay() }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    setNeedsDisplay()
  }

  override func draw(_ rect: CGRect) {
    guard let ctx = UIGraphicsGetCurrentContext(), let a = model.attract, a.begun > 0 else { return }
    let board = a.board
    let reduced = UIAccessibility.isReduceMotionEnabled
    let look = board.scene.look ?? "day"
    let filter: CALayerContentsFilter = SceneID.shown(look) == "bw" ? .nearest : .linear
    if layer.magnificationFilter != filter { layer.magnificationFilter = filter }
    board.useLook(look, reduced: reduced)
    if let replay = model.attractReplay {
      PitchRenderer.draw(
        in: ctx, size: bounds.size, camera: replay.camera, scene: replay.scene, look: look, reduced: reduced,
        scenery: true)
    } else {
      PitchRenderer.draw(
        in: ctx, size: bounds.size, camera: board.shownCamera, scene: board.scene, look: look,
        effects: board.effects, time: board.lookTime, reduced: reduced, scenery: true)
    }
  }
}

/// Every press on the remote, wherever the focus is, counted as someone at the TV (the
/// menu's idle time, a kiosk pitch's waits). A gesture recognizer on the window that
/// never recognizes: it notes the press and fails at once, so the press goes on to the
/// focused control exactly as before.
struct RemoteActivity: UIViewRepresentable {
  let model: DisplayModel
  func makeUIView(context: Context) -> Host { Host(model: model) }
  func updateUIView(_ view: Host, context: Context) {}

  final class Host: UIView {
    let model: DisplayModel
    init(model: DisplayModel) {
      self.model = model
      super.init(frame: .zero)
      isUserInteractionEnabled = false
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
    override func didMoveToWindow() {
      super.didMoveToWindow()
      guard let window else { return }
      // the iPad's window outlives a pitch display: one recognizer, told the newest model
      if let r = window.gestureRecognizers?.lazy.compactMap({ $0 as? Recognizer }).first {
        r.model = model
        return
      }
      let r = Recognizer(target: nil, action: nil)
      r.model = model
      window.addGestureRecognizer(r)
    }
  }

  final class Recognizer: UIGestureRecognizer, UIGestureRecognizerDelegate {
    weak var model: DisplayModel?
    override init(target: Any?, action: Selector?) {
      super.init(target: target, action: action)
      cancelsTouchesInView = false
      delaysTouchesBegan = false
      delaysTouchesEnded = false
      delegate = self
    }
    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent) {
      model?.remote()
      state = .failed
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
      model?.remote()
      state = .failed
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
      true
    }
  }
}
