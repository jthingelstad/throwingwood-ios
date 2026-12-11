import KubbPitch
import KubbRenderer
import SwiftUI

/// Join with a code (2.1.2, the Arriving board's third phone; the web's `openJoinCode`):
/// one screen that takes the whole code as the host read it out or a pasted link, shows
/// "Pitch K7Q2XBM49HFT" as soon as it reads as one, and JOIN opens that pitch. Anything
/// else says so under the field and keeps the letters.
struct JoinCodeRows: View {
  @Bindable var model: GameModel
  /// A wrong code is said once the field is left or JOIN is pressed, never while typing.
  @State private var loud = false
  @FocusState private var focused: Bool
  private var code: String? { JoinCode.read(model.joinInput) }
  private var said: String {
    if let code { return JoinWords.found(code) }
    if loud, !model.joinInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return JoinWords.wrong }
    return ""
  }
  var body: some View {
    HStack(alignment: .firstTextBaseline) {
      Text(JoinWords.title).cardTitle()
      Spacer(minLength: 8)
      QuietButton(JoinWords.cancel) { model.screen = model.joinReturn }
    }
    Text(JoinWords.lead).fixedSize(horizontal: false, vertical: true)
    TextField(JoinWords.label, text: $model.joinInput)
      .font(.system(size: 18, design: .monospaced)).tracking(1.4)
      .textFieldStyle(.roundedBorder).textInputAutocapitalization(.never)
      .autocorrectionDisabled().submitLabel(.go)
      .focused($focused)
      .onSubmit(submit)
      .onChange(of: model.joinInput) { loud = false }
      .onChange(of: focused) { _, on in if !on { loud = true } }
      .accessibilityLabel(JoinWords.label)
      .onAppear { focused = true }
    Text(said).font(bodyFont(15, code == nil ? .regular : .bold))
      .foregroundStyle(code == nil ? Color.woodMuted : Color.woodInk)
      .frame(minHeight: 20, alignment: .leading)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityAddTraits(.updatesFrequently)
    Button(action: submit) { Text(JoinWords.join).frame(maxWidth: .infinity) }
      .buttonStyle(WoodButton(accent: true))
      .disabled(code == nil && PitchLink(model.joinInput) == nil)
  }
  private func submit() {
    loud = true
    if !model.joinCode(model.joinInput) {
      focused = true
      AccessibilityNotification.Announcement(JoinWords.wrong).post()
    }
  }
}

/// The welcome (the 1.0 design's "Pitch link welcome", 2.1.2's Arriving board; the web's
/// `welcomeCard`, #342): a device that has never thrown, arriving on someone else's pitch,
/// sees the pitch first: its scene's picture, "YOU'RE INVITED · SNOW", the pitch's name,
/// who invited them and who is already on a side, two sentences on kubb, their generated
/// name with CHANGE, JOIN THE GAME, and the quiet JUST WATCH and HOW TO THROW.
struct WelcomeCard: View {
  let model: GameModel, online: OnlinePitch
  private var host: String? { online.members.first { $0.host && !$0.you }?.name }
  /// Who is already on a side, people and bots by name, in throwing order.
  private var people: [(id: String, name: String, side: String, face: PitchFace?)] {
    ["A", "B"].flatMap { side in
      online.players(side).compactMap { entry -> (id: String, name: String, side: String, face: PitchFace?)? in
        switch entry {
        case .member(let m): m.you ? nil : (m.id, m.name, side, online.faceOf(m.id))
        case .seat(let s): (s.id, s.name, side, online.faceOf(s.id, level: s.shownLevel))
        }
      }
    }
  }
  var body: some View {
    ScenePostcard(scenery: online.board.scene.scenery, id: online.lobbyScene)
      // the card's width, cropped to a height that leaves JOIN THE GAME on a phone's first look
      .frame(maxWidth: .infinity).frame(height: 140)
      .clipped()
      .clipShape(RoundedRectangle(cornerRadius: 4))
      .accessibilityHidden(true)
    Text(WelcomeWords.invitedKicker(online.lobbySceneName)).labelStyle()
    Text(WelcomeWords.title(pitch: online.pitchName, host: host)).cardTitle()
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityAddTraits(.isHeader)
    if let asked = WelcomeWords.askedLine(pitch: online.pitchName, host: host) {
      Text(asked).font(bodyFont(16)).fixedSize(horizontal: false, vertical: true)
    }
    if !people.isEmpty {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(people, id: \.id) { p in
          HStack(spacing: 6) {
            // each with their face (3.0, web #403)
            if let face = p.face { FacePicture(face: face, size: 22) }
            Text("\(Text(p.name).bold()) · \(WelcomeWords.side(p.side))")
              .font(bodyFont(15))
          }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)
            .overlay(alignment: .bottom) { Rectangle().fill(Color.woodHairline).frame(height: TW.hairline) }
        }
      }
    }
    Text(WelcomeWords.kubb).font(bodyFont(17)).fixedSize(horizontal: false, vertical: true)
    Text(WelcomeWords.youWillBe).labelStyle()
    PlayerLine(model: model)
    Button { model.welcomeCode = nil } label: { Text(WelcomeWords.join).frame(maxWidth: .infinity) }
      .buttonStyle(WoodButton(accent: true))
    HStack(spacing: 16) {
      QuietButton(WelcomeWords.watch) {
        model.welcomeCode = nil
        model.enter(online.link.observing(true), create: false)
      }
      QuietButton(WelcomeWords.howto, action: model.openHowTo)
    }
  }
}
