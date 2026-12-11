import KubbPitch
import KubbRenderer
import SwiftUI

/// The PIN (2.1.2, the Pin board; the web's src/ui/pin.js and PROTOCOL.md 4c): the
/// host's row in the lobby, and the card someone new meets at a pitch with one. The
/// digits are kept in memory only (OnlinePitch, PinGate) and never counted or logged.

/// The lobby's PIN row, under Who can find it (or Who can join where About this pitch is
/// hidden): for the host "PIN to get in (optional)", four numbers (None when empty),
/// SAVE, CLEAR and the note pin.js picks; for everyone else only "This pitch has a PIN.
/// Ask the host." while it has one. Never on a house pitch (`pinRowNote` is nil there).
struct PinRow: View {
  let model: GameModel, online: OnlinePitch
  @State private var digits = ""
  @FocusState private var typing: Bool

  var body: some View {
    if let note = online.pinRowNote {
      VStack(alignment: .leading, spacing: 8) {
        if online.pitchFixed {
          FixedPinValue(online: online)
        } else if online.isHost {
          (Text(PinWords.rowTitle) + Text(" " + PinWords.optional).foregroundStyle(Color.woodMuted))
            .labelStyle()
            .accessibilityLabel("\(PinWords.rowTitle), optional")
          HStack(spacing: 10) {
            TextField(PinWords.none, text: $digits, prompt: Text(PinWords.noPin).foregroundStyle(Color.woodMuted))
              .keyboardType(.numberPad).autocorrectionDisabled()
              .font(displayFont(30, relativeTo: .title))
              .multilineTextAlignment(.center)
              .focused($typing)
              .padding(.horizontal, 10)
              .frame(maxWidth: 180, minHeight: TW.touch)
              .background(Color.woodPaper, in: RoundedRectangle(cornerRadius: TW.controlRadius))
              .overlay(RoundedRectangle(cornerRadius: TW.controlRadius).strokeBorder(Color.woodInk, lineWidth: TW.line))
              .accessibilityLabel(PinWords.rowTitle)
              .accessibilityIdentifier("pin-field")
              .onChange(of: digits) { _, text in
                // numbers only, four at most (the web's input filter)
                let kept = String(text.filter(\.isASCII).filter(\.isNumber).prefix(4))
                if kept != text { digits = kept }
              }
            Button(PinWords.save) { save() }.buttonStyle(WoodButton())
              .disabled(!PinWords.isPin(digits) || digits == online.shownPinDigits)
            if online.pinOn || !digits.isEmpty {
              QuietButton(PinWords.clear) { clear() }
            }
            Spacer(minLength: 0)
          }
        }
        Text(note).helperText()
      }
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("pin-row")
      // the digits this device set, shown once the pitch says it has a PIN; forgotten
      // with it (OnlinePitch.shownPinDigits); not over what is being typed
      .onAppear { digits = online.shownPinDigits ?? "" }
      .onChange(of: online.shownPinDigits) { _, shown in if !typing { digits = shown ?? "" } }
    }
  }

  private func save() {
    guard PinWords.isPin(digits) else { return }
    typing = false
    online.setPin(digits)
  }
  private func clear() {
    typing = false
    digits = ""
    if online.pinOn { online.setPin(nil) }
  }
}

/// 3.0, a pitch whose PIN is its record's (the web's pin.js read-only row): "PIN to get
/// in", None or ••••, and SHOW / HIDE only on the device that made the pitch.
private struct FixedPinValue: View {
  let online: OnlinePitch
  @State private var shown = false
  var body: some View {
    let mine = online.shownPinDigits
    FormRow(PinWords.rowTitle) { _ in
      HStack(spacing: 10) {
        Text(!online.pinOn ? PinWords.noPin : (mine != nil && shown) ? mine! : PinWords.hidden)
          .font(bodyFont(15, .bold))
          .accessibilityIdentifier("pin-value")
        if mine != nil {
          QuietButton(shown ? PinWords.hide : PinWords.show) { shown.toggle() }
            .accessibilityIdentifier("pin-show")
        }
      }
    }
    .onChange(of: mine) { _, now in if now == nil { shown = false } }
  }
}

/// The card someone new meets at a pitch with a PIN (the web's `pinGate`): the scene's
/// picture, "YOU'RE INVITED · SNOW", the pitch's name, the lock and whose pitch it is,
/// four boxes, the wrong or wait line, JOIN (the go, on with four numbers), a number pad,
/// and JUST WATCH (not for a watcher, who is asked too) and CANCEL. It stands until the
/// pitch takes a join; a later refusal (full, gone) closes it onto that card.
struct PinGateCard: View {
  let model: GameModel
  let gate: PinGate
  /// JUST WATCH: someone joining to play may watch instead (asked for the PIN too).
  var watch: (() -> Void)?

  @Environment(\.screenGeometry) private var screen
  /// The rows under the picture, measured: the picture takes only the height they leave.
  @State private var restHeight: CGFloat = 0

  /// The scene picture's height: 16:7 of the card's width where the screen has the room,
  /// shorter where it has less, and none under 44 pt, so the pad is always whole in view
  /// (a 16e upright would otherwise scroll its last row away).
  private var pictureHeight: CGFloat {
    let width = min(screen.size.width - 2 * TW.cardSide, 400) - 2 * TW.cardPadding
    let full = max(0, width) * 7 / 16
    guard screen.size.height > 0, !screen.wide else { return full }
    // the card's top edge, its padding, the pinned button row and the gaps between rows
    let room = screen.size.height - screen.safe.top - screen.safe.bottom
      - TW.cardTop - TW.cardSide - 2 * TW.cardPadding - (TW.touch + 14) - 12
    let spare = room - restHeight
    return spare >= 44 ? min(full, spare) : 0
  }

  var body: some View {
    CardScreen(width: 400) {
      VStack(alignment: .leading, spacing: 12) {
        if let scenery = model.pitch?.scene.scenery, pictureHeight > 0 {
          ScenePostcard(scenery: scenery, id: gate.scene)
            .frame(maxWidth: .infinity)
            .frame(height: pictureHeight)
            .clipShape(RoundedRectangle(cornerRadius: TW.controlRadius))
            .overlay(RoundedRectangle(cornerRadius: TW.controlRadius).strokeBorder(Color.woodInk, lineWidth: TW.line))
        }
        VStack(alignment: .leading, spacing: 12) {
          Text(gate.kicker).labelStyle().foregroundStyle(Color.woodMuted)
          Text(gate.title).cardTitle()
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "lock.fill").font(.system(size: 16, weight: .bold)).accessibilityHidden(true)
            Text(gate.has).font(bodyFont(16, .semibold)).fixedSize(horizontal: false, vertical: true)
          }
          .accessibilityElement(children: .combine)
          PinBoxes(digits: gate.digits, spoken: gate.spokenValue)
          if let said = gate.said {
            Text(said).font(bodyFont(15, .bold)).fixedSize(horizontal: false, vertical: true)
              .accessibilityIdentifier("pin-said")
          }
          TimelineView(.periodic(from: .now, by: 1)) { context in
            Button(PinWords.join) { gate.join() }
              .buttonStyle(WoodButton(accent: true))
              .frame(maxWidth: .infinity)
              .disabled(!gate.canJoin(now: context.date))
              .accessibilityIdentifier("pin-join")
          }
          PinPad(press: gate.press)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { restHeight = $0 }
      }
    } buttons: {
      ButtonRow {
        QuietButton(PinWords.cancel, action: model.home)
      } trailing: {
        if let watch { QuietButton(PinWords.watch, action: watch) }
      }
    }
    .onChange(of: gate.said) { _, said in
      guard let said, UIAccessibility.isVoiceOverRunning else { return }
      AccessibilityNotification.Announcement(said).post()
    }
  }
}

/// Four boxes, a number in each as typed; to VoiceOver one element, "PIN, four numbers",
/// with how many are typed (never the numbers).
struct PinBoxes: View {
  let digits: String
  let spoken: String
  var body: some View {
    let typed = Array(digits)
    HStack(spacing: 10) {
      ForEach(0..<4, id: \.self) { i in
        Text(i < typed.count ? String(typed[i]) : " ")
          .font(displayFont(34, relativeTo: .largeTitle))
          .frame(width: 56, height: 64)
          .background(Color.woodPaper, in: RoundedRectangle(cornerRadius: TW.controlRadius))
          .overlay(
            RoundedRectangle(cornerRadius: TW.controlRadius)
              .strokeBorder(i == typed.count ? Color.woodInk : Color.woodInk.opacity(0.6), lineWidth: TW.line))
      }
    }
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(PinWords.boxes)
    .accessibilityValue(spoken)
    .accessibilityIdentifier("pin-boxes")
  }
}

/// The number pad: 1 to 9, a blank, 0 and delete ("Delete" to VoiceOver). Always shown:
/// a phone is a touchscreen, and the boxes take no keyboard.
struct PinPad: View {
  let press: (PinGate.Key) -> Void
  private let rows: [[PinGate.Key?]] = [
    [.digit(1), .digit(2), .digit(3)],
    [.digit(4), .digit(5), .digit(6)],
    [.digit(7), .digit(8), .digit(9)],
    [nil, .digit(0), .delete],
  ]
  var body: some View {
    Grid(horizontalSpacing: 8, verticalSpacing: 8) {
      ForEach(0..<rows.count, id: \.self) { r in
        GridRow {
          ForEach(0..<3, id: \.self) { c in
            if let key = rows[r][c] {
              Button { press(key) } label: { label(key) }
                .buttonStyle(WoodButton())
                .accessibilityLabel(key == .delete ? PinWords.delete : name(key))
            } else {
              Color.clear.frame(minHeight: TW.touch).accessibilityHidden(true)
            }
          }
        }
      }
    }
    .frame(maxWidth: 300)
    .frame(maxWidth: .infinity)
    .accessibilityIdentifier("pin-pad")
  }
  @ViewBuilder private func label(_ key: PinGate.Key) -> some View {
    Group {
      if case .digit(let d) = key {
        Text(String(d))
      } else {
        Image(systemName: "delete.left").font(.system(size: 20, weight: .bold))
      }
    }
    .frame(maxWidth: .infinity, minHeight: TW.touch - 8)
  }
  private func name(_ key: PinGate.Key) -> String {
    if case .digit(let d) = key { return String(d) }
    return PinWords.delete
  }
}
