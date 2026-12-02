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
  static let stayOnLine = "On: the TV never sleeps on this screen, and anyone can scan its code and play."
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
struct TVAttract: View {
  @Bindable var model: TVModel
  @Environment(\.accessibilityReduceMotion) private var reduced
  var body: some View {
    ZStack {
      TVAttractBoard(model: model).ignoresSafeArea()
      // the menu's dim: the pitch stays the picture, the menu reads over it
      Color(SceneSkin.day.ink).opacity(model.menuShown ? 0.28 : 0).ignoresSafeArea()
        .allowsHitTesting(false)
      TVScreensaver(model: model)
        .opacity(model.menuShown ? 0 : 1)
        .accessibilityHidden(model.menuShown)
      TVStart(model: model)
        .opacity(model.menuShown ? 1 : 0)
        .disabled(!model.menuShown)
        .accessibilityHidden(!model.menuShown)
      if !model.menuShown { TVWakeCover(model: model) }
      if TVModel.probing {
        Text(model.attractProbe).font(text(14)).opacity(0.01)
          .accessibilityIdentifier("attract-probe").accessibilityLabel(model.attractProbe)
      }
    }
    // Reduce Motion: the menu goes and comes back with no fade
    .animation(reduced ? nil : .easeInOut(duration: KioskTune.fade), value: model.menuShown)
    .background(RemoteActivity(model: model))
  }
}

/// The start menu over the attract match: two things, big, and the kiosk's two settings.
struct TVStart: View {
  @Bindable var model: TVModel
  @FocusState private var hostFocused: Bool
  var body: some View {
    HStack(alignment: .center, spacing: 70) {
      Plate {
        VStack(alignment: .leading, spacing: 18) {
          Text("Kubb").font(display(56)).foregroundStyle(Color.tvInk)
          Text("Throwing Wood").font(display(104)).foregroundStyle(Color.tvInk)
            .lineLimit(1).minimumScaleFactor(0.8)
          Text("Show the match on the TV. Throw with your phone.").font(text(30)).foregroundStyle(Color.tvInk)
          if !model.notice.isEmpty { Text(model.notice).font(text(28, .bold)).foregroundStyle(Color.tvInk) }
        }
        .frame(width: 680, alignment: .leading)
      }
      VStack(alignment: .leading, spacing: 36) {
        TVButton(title: TVWords.host, line: TVWords.hostLine, go: true) { model.host() }
          .focused($hostFocused)
          .prefersDefaultFocus(true, in: namespace)
        TVButton(title: TVWords.watch, line: TVWords.watchLine) { model.openGames() }
        Plate {
          VStack(alignment: .leading, spacing: 14) {
            setting(KioskWords.stayOn, [("on", KioskWords.on), ("off", KioskWords.off)], model.kioskOn ? "on" : "off") {
              model.kioskOn = $0 == "on"
            }
            Text(KioskWords.stayOnLine).font(text(22)).foregroundStyle(Color.tvInk)
              .fixedSize(horizontal: false, vertical: true)
            setting(KioskWords.sound, [("quiet", KioskWords.quiet), ("off", KioskWords.off)], model.attractSound ? "quiet" : "off") {
              model.attractSound = $0 == "quiet"
            }
          }
        }
      }
      .frame(width: 820)
    }
    .padding(70)
    .focusScope(namespace)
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

  private func setting(
    _ label: String, _ choices: [(String, String)], _ value: String, pick: @escaping (String) -> Void
  ) -> some View {
    HStack(spacing: 16) {
      Text(label).font(text(22, .bold)).foregroundStyle(Color.tvInk)
        .frame(width: 330, alignment: .leading)
      ForEach(choices, id: \.0) { choice in
        let on = choice.0 == value
        Button {
          model.remote()
          pick(choice.0)
        } label: { SceneChip(name: choice.1, picked: on) }
          .buttonStyle(.plain)
          .accessibilityLabel(label.capitalized + ", " + choice.1.lowercased() + (on ? ", selected" : ""))
          .accessibilityIdentifier("setting-\(label == KioskWords.stayOn ? "kiosk" : "sound")-\(choice.0)")
      }
    }
    .focusSection()
  }
}

/// The screensaver: the match, and in its lower left a QR code to play with "Play now"
/// and the link under it, the game's name small in a corner, and nothing else. A replay
/// says so in the corner. The words move a few points every few minutes, on paper rather
/// than white, so a TV left on is spared.
struct TVScreensaver: View {
  let model: TVModel
  var body: some View {
    let look = model.attractLook
    let paint = TVPaint(SceneSkin.of(look), look: look)
    ZStack {
      VStack {
        HStack(alignment: .top) {
          if model.attractReplay != nil {
            Text(TVWords.replay).font(display(30)).onPitch(paint, shadow: 2).opacity(0.85)
          }
          Spacer()
          Text(KioskWords.name).font(display(32)).onPitch(paint, shadow: 2).opacity(0.8)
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
      Text(KioskWords.playNow).font(display(48)).foregroundStyle(Color.tvInk)
      QRCode(text: PitchLink(code)?.url.absoluteString ?? "https://throwingwood.com/p/" + code, ground: Color.tvPaper)
        .frame(width: 210, height: 210)
        .accessibilityLabel("Join code for pitch \(code)")
        .accessibilityIdentifier("attract-qr")
      Text("throwingwood.com/p/" + code).font(text(22, .semibold)).foregroundStyle(Color.tvInk)
        .accessibilityIdentifier("attract-code").accessibilityLabel(code)
    }
    .padding(18)
    .background(RoundedRectangle(cornerRadius: 12).fill(Color.tvPaper))
    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.tvInk, lineWidth: 4))
    .opacity(0.94)
  }
}

/// The screensaver's cover: the one thing with the focus while the menu is away, so the
/// remote's first press (SELECT, a direction, Play/Pause or Menu) only brings the menu
/// back, and never presses a menu button nobody can see.
struct TVWakeCover: View {
  let model: TVModel
  @FocusState private var focused: Bool
  var body: some View {
    Button { model.wake() } label: {
      Color.clear.contentShape(Rectangle()).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .buttonStyle(BareButton())
    .focused($focused)
    .onAppear { focused = true }
    .onMoveCommand { _ in model.wake() }
    .onPlayPauseCommand { model.wake() }
    .onExitCommand { model.wake() }
    .ignoresSafeArea()
    .accessibilityLabel("Show the menu")
    .accessibilityIdentifier("screensaver")
  }
}

/// The attract match, full screen, drawn by the kit's renderer as a pitch's match is
/// (TVBoardView): a display link moves it on while the start screen shows.
struct TVAttractBoard: UIViewRepresentable {
  let model: TVModel
  func makeUIView(context: Context) -> TVAttractView { TVAttractView(model: model) }
  func updateUIView(_ view: TVAttractView, context: Context) { view.setNeedsDisplay() }
}

@MainActor final class TVAttractView: UIView {
  private let model: TVModel
  private var link: CADisplayLink?
  private var previous: CFTimeInterval?

  init(model: TVModel) {
    self.model = model
    super.init(frame: .zero)
    isOpaque = true
    backgroundColor = UIColor(Color(SceneSkin.day.field))
    contentMode = .redraw
    contentScaleFactor = 1
    isUserInteractionEnabled = false
  }
  required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    contentScaleFactor = 1
    link?.invalidate()
    link = nil
    previous = nil
    guard window != nil else { return }
    let l = CADisplayLink(target: self, selector: #selector(step(_:)))
    l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
    l.add(to: .main, forMode: .common)
    link = l
  }

  @objc private func step(_ link: CADisplayLink) {
    let now = link.timestamp
    let dt = min(0.1, previous.map { now - $0 } ?? 1.0 / 60)
    previous = now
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
      PitchRenderer.draw(in: ctx, size: bounds.size, camera: replay.camera, scene: replay.scene, look: look, reduced: reduced)
    } else {
      PitchRenderer.draw(
        in: ctx, size: bounds.size, camera: board.shownCamera, scene: board.scene, look: look,
        effects: board.effects, time: board.lookTime, reduced: reduced)
    }
  }
}

/// Every press on the remote, wherever the focus is, counted as someone at the TV (the
/// menu's idle time, a kiosk pitch's waits). A gesture recognizer on the window that
/// never recognizes: it notes the press and fails at once, so the press goes on to the
/// focused control exactly as before.
struct RemoteActivity: UIViewRepresentable {
  let model: TVModel
  func makeUIView(context: Context) -> Host { Host(model: model) }
  func updateUIView(_ view: Host, context: Context) {}

  final class Host: UIView {
    let model: TVModel
    init(model: TVModel) {
      self.model = model
      super.init(frame: .zero)
      isUserInteractionEnabled = false
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
    override func didMoveToWindow() {
      super.didMoveToWindow()
      guard let window, !(window.gestureRecognizers ?? []).contains(where: { $0 is Recognizer }) else { return }
      let r = Recognizer(target: nil, action: nil)
      r.model = model
      window.addGestureRecognizer(r)
    }
  }

  final class Recognizer: UIGestureRecognizer, UIGestureRecognizerDelegate {
    weak var model: TVModel?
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
