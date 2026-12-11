import KubbPitch
import KubbRenderer
import SwiftUI

// The start screen's menu, scene first, and the hollers at TV size (Throwing Wood 2.1.2,
// the canvas's Devices, Scenes and Hollers boards; docs/TVOS.md "The screens"). Shared by
// the Apple TV and the iPad's pitch display, never forked per app.

/// The start menu over the attract match (the Devices board's "Apple TV · start, scene
/// first, watch what's on"): the game's name and its few things on the left, Playing now on
/// the right, each a row to watch on this screen. PLAY A BOT, PRACTICE and START A PITCH
/// HERE open the scene picker first. The kiosk's switches are behind SETTINGS.
struct DisplayStart: View {
  @Bindable var model: DisplayModel
  @FocusState private var hostFocused: Bool
  @State private var settingsOpen = false
  @State private var signingIn = false
  @State private var pitchesOpen = false
  @Namespace private var namespace
  private var covered: Bool { model.picking != nil || settingsOpen || signingIn || pitchesOpen }
  var body: some View {
    ZStack {
      menu
        .opacity(covered ? 0 : 1)
        .disabled(covered)
        .accessibilityHidden(covered)
      if let what = model.picking, let scenery = model.attract?.board.scene.scenery {
        picker(what, scenery)
      }
      if settingsOpen {
        DisplaySettingsCard(
          model: model,
          signIn: {
            settingsOpen = false
            model.account.beginSignIn()
            signingIn = true
          }
        ) {
          settingsOpen = false
          hostFocused = true
        }
      }
      if signingIn {
        TVSignInCard(account: model.account) {
          model.account.endSignIn()
          signingIn = false
          hostFocused = true
        }
      }
      if pitchesOpen {
        TVYourPitchesCard(account: model.account) { p in
          pitchesOpen = false
          model.hostOwn(p)
        } close: {
          pitchesOpen = false
          hostFocused = true
        }
      }
    }
    .task { await model.pollPlayingNow() }
    // a signed-in TV (3.0): who it is, from its kept session
    .task(id: model.accountsOn) { if model.accountsOn { await model.account.refresh() } }
    #if targetEnvironment(simulator)
      .task {
        if DisplayModel.review == "picker" { model.pickScene(for: .bot) }
        if DisplayModel.review == "signin" {
          let m = TVSignInModel(api: model.account.api)
          model.account.reviewSignIn(m)
          m.review(code: "K7QM3RXT")
          signingIn = true
        }
        if DisplayModel.review == "lobby" {
          model.pickScene(for: .host)
          model.picked("snow")
        }
      }
    #endif
  }

  private var menu: some View {
    HStack(alignment: .top, spacing: 48) {
      DisplayPlate {
        VStack(alignment: .leading, spacing: 26) {
          Text(TVHomeWords.title).font(bigDisplay(84)).foregroundStyle(Color.displayInk)
            .lineLimit(1).minimumScaleFactor(0.7)
          DisplayButton(title: TVHomeWords.host, go: true, wide: true) { model.pickScene(for: .host) }
            .focused($hostFocused)
            .remoteDefaultFocus(in: namespace)
            .accessibilityIdentifier("display-host")
          if model.accountsOn, model.account.signedIn {
            // the owner's lasting pitches, hosted here (3.0; docs/TVOS.md "Signing in")
            DisplayButton(title: TVSignInWords.yourPitches, wide: true) { pitchesOpen = true }
              .accessibilityIdentifier("tv-your-pitches")
          }
          #if os(tvOS)
            // the TV's own pitch, thrown with the remote (docs/TVOS.md "Playing on the TV")
            DisplayButton(title: TVHomeWords.playBot, wide: true) { model.pickScene(for: .bot) }
              .accessibilityIdentifier("tv-play-computer")
            DisplayButton(title: TVHomeWords.practice, wide: true) { model.pickScene(for: .practice) }
              .accessibilityIdentifier("tv-practice")
          #endif
          if !DisplayDevice.isTV {
            // the iPad's way back to the game (a TV's display is the whole app)
            DisplayButton(title: DisplayWords.home, wide: true) { model.home() }
              .accessibilityIdentifier("display-home")
          }
          HStack(spacing: 40) {
            #if os(tvOS)
              DisplayLink(title: TVHomeWords.checkRemote) { model.calibrate() }
                .accessibilityIdentifier("tv-check-remote")
            #endif
            DisplayLink(title: TVHomeWords.settings) { settingsOpen = true }
              .accessibilityIdentifier("display-settings")
          }
          .remoteSection()
          if !model.notice.isEmpty {
            Text(model.notice).font(bigText(26, .bold)).foregroundStyle(Color.displayInk)
              .fixedSize(horizontal: false, vertical: true)
          }
          #if os(tvOS)
            // versions.json's line, plain text, until this TV closes it
            if let text = model.announcement {
              Text(verbatim: text).font(bigText(26)).foregroundStyle(Color.displayInk)
                .fixedSize(horizontal: false, vertical: true)
              DisplayButton(title: DisplayWords.closeAnnouncement, small: true) { model.closeAnnouncement() }
                .accessibilityIdentifier("close-announcement")
            }
          #endif
          Spacer(minLength: 0)
        }
        .frame(width: 620, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
      }
      .remoteSection()
      DisplayPlate {
        VStack(alignment: .leading, spacing: 0) {
          Text(TVHomeWords.playingNow(screen: DisplayDevice.word)).font(bigText(26, .bold))
            .tracking(1.5).foregroundStyle(Color.displayMuted)
            .padding(.bottom, 18)
          if model.isOn(.openGames) {
            playingNow
          }
          Spacer(minLength: 0)
          DisplayLink(title: TVHomeWords.watchCode) { model.openGames() }
            .accessibilityIdentifier("display-watch-code")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      }
      .remoteSection()
    }
    .padding(.horizontal, 20).padding(.vertical, 10)
    .remoteFocusScope(namespace)
    // back from the screensaver the focus is on START A PITCH HERE, once the menu takes it
    // again (it is off for the remote until then, and the cover goes in the same change)
    .onChange(of: model.menuShown, initial: true) { _, shown in
      guard shown, !covered else { return }
      hostFocused = true
      Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(80))
        if model.menuShown, !covered { hostFocused = true }
      }
    }
  }

  @ViewBuilder private var playingNow: some View {
    let rows = model.playingNow
    if rows.isEmpty {
      Text(
        model.playingState == .looking
          ? TVHomeWords.loading : model.playingState == .failed ? TVHomeWords.failed : TVHomeWords.nothingOn
      )
      .font(bigText(28)).foregroundStyle(Color.displayInk)
      .fixedSize(horizontal: false, vertical: true)
    }
    ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
      if i > 0 { Rectangle().fill(Color.displayGo.opacity(0.55)).frame(height: 2).padding(.vertical, 6) }
      PlayingNowRow(row: row, scenery: model.attract?.board.scene.scenery) { model.watch(row.pitch) }
        .accessibilityIdentifier("playing-\(row.pitch)")
    }
  }

  private func picker(_ what: DisplayModel.PickFor, _ scenery: PitchScene) -> some View {
    let go: (String) -> String =
      switch what {
      case .host: TVHomeWords.startOn
      case .bot: SceneWords.play
      case .practice: TVHomeWords.practiceOn
      }
    #if os(tvOS)
      let level: Binding<String>? = what == .bot ? $model.playLevel : nil
    #else
      let level: Binding<String>? = nil
    #endif
    return ScenePicker(
      scenery: scenery, row: .catalogueScenes, value: model.lastScene, go: go, level: level
    ) { picked in
      model.picked(picked)
      if picked == nil { hostFocused = true }
    }
  }
}

/// One pitch playing now: its scene's picture, its name and its line. SELECT watches it
/// on this screen.
struct PlayingNowRow: View {
  let row: TVHomeWords.Row
  let scenery: PitchScene?
  let action: () -> Void
  var body: some View {
    Button(action: action) { Label(row: row, scenery: scenery) }
      .buttonStyle(BareButton())
      .accessibilityLabel(row.title + ", " + row.line)
      .accessibilityHint("Watch it on this \(DisplayDevice.word)")
  }
  private struct Label: View {
    let row: TVHomeWords.Row
    let scenery: PitchScene?
    @Environment(\.isFocused) private var focused
    var body: some View {
      HStack(spacing: 26) {
        ScenePicture(id: row.scene, scenery: scenery)
          .frame(width: 150, height: 92)
          .clipShape(RoundedRectangle(cornerRadius: 8))
          .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.displayInk, lineWidth: 4))
        VStack(alignment: .leading, spacing: 4) {
          Text(row.title).font(bigText(34, .bold)).foregroundStyle(Color.displayInk).lineLimit(1)
          Text(row.line).font(bigText(26)).foregroundStyle(Color.displayMuted).lineLimit(1)
        }
        Spacer(minLength: 12)
        Text(PlayingNow.watch).font(bigDisplay(30)).foregroundStyle(Color.displayInk)
          .opacity(focused ? 1 : 0)
      }
      .padding(.horizontal, 14).padding(.vertical, 10)
      .background(RoundedRectangle(cornerRadius: 10).fill(focused ? Color.displayGo.opacity(0.35) : Color.clear))
      .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.displayInk, lineWidth: focused ? 5 : 0))
      .scaleEffect(focused ? 1.03 : 1)
      .animation(.easeOut(duration: 0.15), value: focused)
    }
  }
}

/// A scene's postcard picture alone (`PitchScene.postcard`), drawn again only when its
/// scene changes: a Playing now row, the lobby's ground.
struct ScenePicture: View, @MainActor Equatable {
  let id: String
  let scenery: PitchScene?
  static func == (a: Self, b: Self) -> Bool { a.id == b.id && (a.scenery == nil) == (b.scenery == nil) }
  var body: some View {
    Canvas { ctx, size in
      guard let scenery else { return }
      ctx.withCGContext { cg in
        PitchRenderer.draw(
          in: cg, size: size, camera: PitchScene.postcard, scene: scenery.dressed(id), look: id, scenery: true)
      }
    }
    .background(Color(SceneSkin.of(id).field))
  }
}

/// A quiet link (CHECK THE REMOTE, SETTINGS, WATCH WITH A CODE): underlined display words,
/// a focus target that turns marigold and lifts.
struct DisplayLink: View {
  let title: String
  var size: CGFloat = 30
  let action: () -> Void
  var body: some View {
    Button(action: action) { Label(title: title, size: size) }
      .buttonStyle(BareButton())
      .accessibilityLabel(title)
  }
  private struct Label: View {
    let title: String
    let size: CGFloat
    @Environment(\.isFocused) private var focused
    @Environment(\.isEnabled) private var enabled
    var body: some View {
      Text(title).font(bigDisplay(size)).underline(true, color: Color.displayInk)
        .foregroundStyle(Color.displayInk)
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(focused ? Color.displayGo : Color.clear))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.displayInk, lineWidth: focused ? 5 : 0))
        .scaleEffect(focused ? 1.08 : 1)
        .opacity(enabled ? 1 : 0.45)
        .animation(.easeOut(duration: 0.15), value: focused)
    }
  }
}

/// SETTINGS: the kiosk's two switches (the 1.x start menu's), and on a TV the remote's lag.
/// Menu or DONE closes it.
struct DisplaySettingsCard: View {
  @Bindable var model: DisplayModel
  /// SIGN IN THIS TV (3.0): the settings card gives way to the sign-in card.
  var signIn: () -> Void = {}
  let close: () -> Void
  @FocusState private var doneFocused: Bool
  var body: some View {
    ZStack {
      Color.displayInk.opacity(0.5).ignoresSafeArea()
      DisplayPlate {
        VStack(alignment: .leading, spacing: 22) {
          Text(TVHomeWords.settings.capitalized).font(bigDisplay(64)).foregroundStyle(Color.displayInk)
          setting(KioskWords.stayOn, [("on", KioskWords.on), ("off", KioskWords.off)], model.kioskOn ? "on" : "off") {
            model.kioskOn = $0 == "on"
          }
          Text(KioskWords.stayOnLine).font(bigText(24)).foregroundStyle(Color.displayInk)
            .fixedSize(horizontal: false, vertical: true)
          setting(KioskWords.sound, [("quiet", KioskWords.quiet), ("off", KioskWords.off)], model.attractSound ? "quiet" : "off") {
            model.attractSound = $0 == "quiet"
          }
          #if os(tvOS)
            Text(TVLatency.stored.map(TVPlayWords.lagNow) ?? TVPlayWords.lagNever).font(bigText(24))
              .foregroundStyle(Color.displayInk)
          #endif
          if model.accountsOn {
            // the TV's account (3.0): sign in by a code a phone confirms, or sign out
            HStack(spacing: 24) {
              Text(model.account.account.map { TVSignInWords.signedIn($0.card?.name) } ?? TVSignInWords.signedOut)
                .font(bigText(24)).foregroundStyle(Color.displayInk)
                .fixedSize(horizontal: false, vertical: true)
              if model.account.signedIn {
                DisplayButton(title: TVSignInWords.signOut, small: true) {
                  Task { await model.account.signOut() }
                }
                .accessibilityIdentifier("tv-signout")
              } else {
                DisplayButton(title: TVSignInWords.signIn, small: true, action: signIn)
                  .accessibilityIdentifier("tv-signin")
              }
            }
            .remoteSection()
          }
          DisplayButton(title: SceneWords.done, go: true, action: close)
            .focused($doneFocused)
            .accessibilityIdentifier("settings-done")
        }
        .frame(width: 1000, alignment: .leading)
      }
    }
    .onAppear { doneFocused = true }
    .onRemoteExit(close)
  }

  private static func settingID(_ label: String) -> String {
    label == KioskWords.stayOn ? "kiosk" : "sound"
  }
  private func setting(
    _ label: String, _ choices: [(String, String)], _ value: String, pick: @escaping (String) -> Void
  ) -> some View {
    HStack(spacing: 16) {
      Text(label).font(bigText(24, .bold)).foregroundStyle(Color.displayInk)
        .frame(width: 360, alignment: .leading)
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

/// Pick a scene (the Scenes board, scene first; the iPhone's PickAScene at TV size): the
/// engine's three labelled rows, Everyday, Demanding and Unreal, each scene as a picture.
/// The focused scene's line shows beside them; SELECT on a scene, or the go button, takes
/// it. From PLAY A BOT the bot's level is chosen here too. Menu closes with nothing taken.
struct ScenePicker: View {
  let scenery: PitchScene
  let row: MatchOption
  let value: String
  /// The go button's words for a scene's name: "PLAY SNOW", "START ON SNOW", "DONE".
  let go: (String) -> String
  /// PLAY A BOT's level (Beginner, Club, Pro), nil where nothing else is chosen.
  var level: Binding<String>? = nil
  let done: (String?) -> Void
  @FocusState private var focused: String?
  @State private var picked: String
  init(
    scenery: PitchScene, row: MatchOption, value: String, go: @escaping (String) -> String,
    level: Binding<String>? = nil, done: @escaping (String?) -> Void
  ) {
    self.scenery = scenery
    self.row = row
    self.value = value
    self.go = go
    self.level = level
    self.done = done
    _picked = State(initialValue: value)
  }
  var body: some View {
    let name = row.choices.first { $0.first == picked }?.last ?? SceneID.entry(picked).name
    ZStack {
      Color.displayPaper.ignoresSafeArea()
      HStack(alignment: .top, spacing: 56) {
        VStack(alignment: .leading, spacing: 18) {
          ForEach(SceneWords.groups, id: \.id) { g in
            let mine = row.scenes(in: g.id)
            if !mine.choices.isEmpty {
              HStack(alignment: .center, spacing: 30) {
                Text(g.word).font(bigText(28, .bold)).foregroundStyle(Color.displayMuted)
                  .frame(width: 190, alignment: .leading)
                  .accessibilityAddTraits(.isHeader)
                ForEach(mine.choices, id: \.self) { choice in
                  let id = choice[0], tile = choice.last ?? id
                  Button { done(id) } label: {
                    ScenePostcardButton(scenery: scenery, id: id, name: tile, picked: id == picked, width: 270)
                  }
                  .buttonStyle(BareButton())
                  .focused($focused, equals: id)
                  .accessibilityLabel(tile + (id == value ? ", selected" : ""))
                  .accessibilityIdentifier("scene-\(id)")
                }
              }
            }
          }
        }
        .remoteSection()
        VStack(alignment: .leading, spacing: 26) {
          Text(SceneWords.pick).font(bigDisplay(64)).foregroundStyle(Color.displayInk)
          Text(SceneWords.line(picked, name)).font(bigText(30)).foregroundStyle(Color.displayInk)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: 150, alignment: .topLeading)
            .accessibilityAddTraits(.updatesFrequently)
          if let level {
            Text(TVHomeWords.whoYouPlay).font(bigText(24, .bold)).foregroundStyle(Color.displayMuted)
            HStack(spacing: 18) {
              ForEach(SeatWords.seatLevels, id: \.self) { l in
                let on = l == level.wrappedValue
                Button { level.wrappedValue = l } label: { SceneChip(name: SeatWords.botName(l), picked: on) }
                  .buttonStyle(BareButton())
                  .accessibilityLabel(SeatWords.botName(l) + (on ? ", selected" : ""))
                  .accessibilityIdentifier("level-\(l)")
              }
            }
            .remoteSection()
          }
          DisplayButton(title: go(name), go: true) { done(picked) }
            .accessibilityIdentifier("scene-go")
          if !DisplayDevice.isTV {
            // an iPad has no Menu button
            DisplayButton(title: SceneWords.cancel) { done(nil) }
          }
        }
        .frame(width: 560, alignment: .leading)
        .remoteSection()
      }
      .padding(.horizontal, 20).padding(.vertical, 20)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .onAppear { focused = row.choices.first { SceneID.shown($0[0]) == value }?[0] ?? row.choices.first?[0] }
    .onChange(of: focused) { _, now in if let now { picked = now } }
    .onRemoteExit { done(nil) }
  }
}

/// A player's king beside their name in the TV's lobby (the Devices board): a signed-in
/// player's avatar from their card, a bot's the Park king, a guest an outline.
struct PlayerKing: View {
  enum Kind: Equatable {
    case card(String), guest
    /// a bot, by its level's avatar (3.0, web #403); nil the club bot's
    case bot(String?)
    init(_ face: PitchFace) {
      switch face {
      case .card(let king): self = .card(king)
      case .bot(let level): self = .bot(level)
      case .guest: self = .guest
      }
    }
  }
  let kind: Kind
  var size: CGFloat = 44
  @Environment(\.displayScale) private var scale
  var body: some View {
    Group {
      switch kind {
      case .card(let king):
        rendered(king)
      case .bot(let level):
        // the bot's level avatar, the web's art (3.0, web #403)
        if let image = Art.bot(level, points: size, scale: scale) {
          Image(decorative: image, scale: scale).resizable().scaledToFit()
        } else {
          rendered("day-king")
        }
      case .guest:
        // a guest's grey mark: the Park king, greyed (3.0, the web's faceImg)
        rendered("day-king").grayscale(1).opacity(0.5)
      }
    }
    .frame(width: size * 0.75, height: size)
    .accessibilityHidden(true)
  }

  @ViewBuilder private func rendered(_ king: String) -> some View {
    if let image = Art.avatar(king, points: size, scale: scale) {
      Image(decorative: image, scale: scale).resizable().scaledToFit()
    } else {
      KingShape().stroke(Color.displayInk, lineWidth: 3)
    }
  }
}

/// A kubb king's outline: a block with its crown's three points.
struct KingShape: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    let crown = r.height * 0.22
    p.move(to: CGPoint(x: r.minX, y: r.maxY))
    p.addLine(to: CGPoint(x: r.minX, y: r.minY))
    p.addLine(to: CGPoint(x: r.minX + r.width * 0.25, y: r.minY + crown))
    p.addLine(to: CGPoint(x: r.midX, y: r.minY))
    p.addLine(to: CGPoint(x: r.maxX - r.width * 0.25, y: r.minY + crown))
    p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
    p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
    p.closeSubpath()
    return p
  }
}

// MARK: - Hollers at TV size (the Hollers board; the iPhone's HollerPops and CrowdLineView)

/// Where the TV's hollers come from: the pitch, or the review pictures' stand-in. The TV
/// shows hollers and never sends one (it has no HOLLER).
@MainActor protocol DisplayHollerFeed {
  var pops: [ShownHoller] { get }
  var crowd: CrowdLine { get }
  var popsShown: Bool { get }
}
extension OnlinePitch: DisplayHollerFeed {}

/// The hollers over the match, at the top under the score: the Crowd line (the watchers'),
/// then each holler popped with its sender's name, an emoji drawn large. Never a control.
struct DisplayHollers: View {
  let feed: any DisplayHollerFeed
  var paint = DisplayPaint.day
  var body: some View {
    let pops = feed.popsShown ? feed.pops : []
    let crowd = feed.popsShown ? feed.crowd : CrowdLine()
    VStack(spacing: 12) {
      if !crowd.isEmpty {
        (Text("👀 ") + Text(Holler.crowdWord.uppercased()).tracking(2).foregroundStyle(paint.muted)
          + Text(" " + crowd.text))
          .font(bigText(28, .bold)).foregroundStyle(paint.ink)
          .multilineTextAlignment(.center).lineLimit(2)
          .padding(.horizontal, 22).padding(.vertical, 8)
          .background(paint.paper.opacity(0.92), in: RoundedRectangle(cornerRadius: 22))
          .transition(.opacity)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(crowd.spoken)
          .accessibilityIdentifier("crowd-line")
      }
      ForEach(pops) { s in
        HStack(alignment: .center, spacing: 18) {
          if let face = s.face { FacePicture(face: face, size: 40) }
          Text(s.name).font(bigText(30, .heavy)).foregroundStyle(paint.ink).lineLimit(1)
          if s.piece.isEmoji {
            Text(s.piece.text).font(.system(size: 64))
          } else {
            Text(s.piece.text).font(bigDisplay(46)).foregroundStyle(paint.ink).lineLimit(1).minimumScaleFactor(0.7)
          }
        }
        .padding(.horizontal, 24).padding(.vertical, s.piece.isEmoji ? 2 : 8)
        .background(RoundedRectangle(cornerRadius: 8).fill(paint.paper))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(paint.ink, lineWidth: 4))
        .background(RoundedRectangle(cornerRadius: 8).fill(paint.ink).offset(x: 5, y: 5))
        .transition(.scale(scale: 0.6).combined(with: .opacity))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(s.spoken)
      }
    }
    .frame(maxWidth: 1000)
    .animation(.easeOut(duration: 0.18), value: pops.map(\.id))
    .animation(.easeOut(duration: 0.18), value: crowd.isEmpty)
    .allowsHitTesting(false)
    .accessibilityIdentifier("hollers")
  }
}

#if targetEnvironment(simulator)
  /// The review pictures' hollers (TV_REVIEW=hollers): two pops and the Crowd line, with
  /// invented names, over the attract match.
  struct ReviewHollers: DisplayHollerFeed {
    let pops = [
      ShownHoller(name: "Brave Birch", piece: .phrase("NICE STICK!"), id: 1),
      ShownHoller(name: "Salty Moss", piece: .emoji("🔥"), id: 2),
    ]
    let crowd = CrowdLine(
      said: [
        CrowdLine.Said(name: "Jolly Pine", piece: .phrase("HOLY COW!"), from: nil, at: 0),
        CrowdLine.Said(name: "Witty Elm", piece: .emoji("🎉"), from: nil, at: 0),
      ], watching: 2)
    let popsShown = true
  }
#endif
