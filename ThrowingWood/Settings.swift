import KubbRenderer
import SwiftUI

/// The name where it is used (`NameRowModel`; 2.1.2, the canvas's Names board, the web's
/// `nameRow`): the name and CHANGE, on the solo card, the lobby (the You row and a side's
/// team name) and the share card. CHANGE opens the picker over the card with the row's
/// label as its title, CANCEL (quiet) and SAVE (go): CANCEL keeps the name, SAVE takes
/// the picked one. The name fits the widest the engine can make (`NameFitTests`); where
/// the name does not fit beside CHANGE (a half-width lobby column), and from the largest
/// three text sizes, CHANGE goes under the name, so no word is broken.
struct NameRowView: View {
  @Bindable var row: NameRowModel
  /// The name's size at the default text size (24 in the lobby, 26 on the solo card).
  var size: CGFloat = 26
  @State private var picking: NamePickerModel?
  @Environment(\.dynamicTypeSize) private var type
  var body: some View {
    Group {
      if type >= .accessibility3 {
        VStack(alignment: .leading, spacing: 8) { name; change }
      } else {
        // on one line where the whole name fits beside the button; else the button goes
        // under it (a team's name in the lobby's half-width column)
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 10) {
            name
            Spacer(minLength: 4)
            change
          }
          VStack(alignment: .leading, spacing: 8) { name; change }
        }
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel(row.label)
    .onChange(of: row.announcement) { _, said in
      if let said { AccessibilityNotification.Announcement(said).post() }
    }
    #if targetEnvironment(simulator)
      // a review picture of CHANGE's sheet (NAME_REVIEW=change)
      .onAppear {
        if ProcessInfo.processInfo.environment["NAME_REVIEW"] == "change" { picking = row.picker() }
      }
    #endif
    .fullScreenCover(item: $picking) { picker in
      NameChangeSheet(picker: picker, title: row.label) { picked in
        if let picked { row.save(picked) }
        picking = nil
      }
    }
  }

  private var name: some View {
    Text(row.text).font(displayFont(size, relativeTo: .title2)).foregroundStyle(Color.woodInk)
      .lineLimit(type >= .accessibility3 ? nil : 1).minimumScaleFactor(0.6)
      .fixedSize(horizontal: false, vertical: true)
  }

  private var change: some View {
    Button(NamePickerModel.changeWord) { picking = row.picker() }.buttonStyle(WoodButton())
      .lineLimit(1).fixedSize()
      .accessibilityLabel(row.changeLabel)
      .accessibilityIdentifier("name-change")
  }
}

extension NamePickerModel: Identifiable {
  public nonisolated var id: ObjectIdentifier { ObjectIdentifier(self) }
}

/// CHANGE's sheet (the web's `nameRow` open()): the row's label as the title, the picker,
/// then CANCEL and SAVE.
struct NameChangeSheet: View {
  let picker: NamePickerModel
  let title: String
  /// The picked name on SAVE, nil on CANCEL.
  let close: (String?) -> Void
  var body: some View {
    CardScreen(width: 440) {
      VStack(alignment: .leading, spacing: 12) {
        Text(title).cardTitle()
        NamePickerView(picker: picker, size: 30)
      }
    } buttons: {
      ButtonRow {
        QuietButton(NamePickerModel.cancelWord) { close(nil) }
      } trailing: {
        Button { close(picker.text) } label: { Text(NamePickerModel.saveWord).frame(minWidth: 96) }
          .buttonStyle(WoodButton(accent: true))
          .accessibilityIdentifier("name-save")
      }
    }
    .presentationBackground(.clear)
  }
}

/// The name picker (`NamePickerModel`; the canvas's Names board, option A; the web's
/// `namePicker`), in Settings and the profile as it is and over a card from CHANGE: the
/// name, a button per word with what it is over it (a tap opens that word's sheet), "Tap
/// a word to choose another.", then "Or take one of these", four names, and SHUFFLE
/// THESE under them.
struct NamePickerView: View {
  @Bindable var picker: NamePickerModel
  var size: CGFloat = 30
  @State private var slot: SlotSheet?
  @Environment(\.dynamicTypeSize) private var type
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(picker.text).font(displayFont(size, relativeTo: .title2)).foregroundStyle(Color.woodInk)
        .lineLimit(type >= .accessibility3 ? nil : 1).minimumScaleFactor(0.6)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityLabel(NamePickerModel.yourName(picker.label, picker.text))
      words
      Text(NamePickerModel.tapWord).helperText()
      Text(NamePickerModel.orTake).labelStyle().foregroundStyle(Color.woodInk).padding(.top, 4)
        .accessibilityHidden(true)
      suggestions
      Button {
        picker.reshuffle()
      } label: {
        Label(NamePickerModel.shuffleWord, systemImage: "shuffle").frame(maxWidth: .infinity)
      }
      .buttonStyle(WoodButton())
      .accessibilityLabel(picker.shuffleLabel)
      .accessibilityIdentifier("name-shuffle")
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel(picker.label)
    .onChange(of: picker.announcement) { _, said in
      if let said { AccessibilityNotification.Announcement(said).post() }
    }
    #if targetEnvironment(simulator)
      // a review picture of a word's sheet (NAME_REVIEW=word: the second word's)
      .onAppear {
        if ProcessInfo.processInfo.environment["NAME_REVIEW"] == "word", picker.slots.count > 1 {
          slot = SlotSheet(slot: 1)
        }
      }
    #endif
    .sheet(item: $slot) { s in
      NameWordSheet(picker: picker, slot: s.slot) { slot = nil }
    }
  }

  private struct SlotSheet: Identifiable {
    let slot: Int
    var id: Int { slot }
  }

  @ViewBuilder private var words: some View {
    let boxes = ForEach(picker.slots) { s in wordBox(s) }
    if type >= .accessibility3 {
      VStack(alignment: .leading, spacing: 10) { prefix; boxes }
    } else {
      HStack(alignment: .bottom, spacing: 10) { prefix; boxes }
    }
  }

  @ViewBuilder private var prefix: some View {
    if let p = picker.prefix {
      Text(p).font(bodyFont(15, .bold, relativeTo: .subheadline)).foregroundStyle(Color.woodInk)
        .frame(minHeight: TW.touch)
    }
  }

  private func wordBox(_ s: NamePickerModel.Slot) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(s.what).font(bodyFont(14, .bold, relativeTo: .subheadline)).foregroundStyle(Color.woodMuted)
        .lineLimit(1).minimumScaleFactor(0.8)
        .accessibilityHidden(true)
      Button {
        slot = SlotSheet(slot: s.slot)
      } label: {
        HStack(spacing: 4) {
          Text(s.word).font(bodyFont(15, .bold, relativeTo: .subheadline))
            .lineLimit(1).minimumScaleFactor(0.6)
          Spacer(minLength: 0)
          Image(systemName: "chevron.down").font(.system(size: 13, weight: .bold))
        }
        .foregroundStyle(Color.woodPaper)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: TW.touch)
        .background(Color.woodInk, in: RoundedRectangle(cornerRadius: TW.controlRadius))
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(NamePickerModel.chooseWord(s.what, s.word))
      .accessibilityIdentifier("name-word-\(s.slot)")
    }
    .frame(maxWidth: .infinity)
  }

  @ViewBuilder private var suggestions: some View {
    let columns = type >= .accessibility1 ? 1 : 2
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
      ForEach(Array(picker.offered.enumerated()), id: \.element.id) { i, s in
        let on = s.text == picker.text
        Button {
          picker.take(s)
        } label: {
          Text(s.text).font(bodyFont(15, .bold, relativeTo: .subheadline))
            .lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(on ? Color.woodPaper : Color.woodInk)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: TW.touch)
            .background(on ? Color.woodInk : Color.woodField, in: RoundedRectangle(cornerRadius: TW.controlRadius))
            .overlay(RoundedRectangle(cornerRadius: TW.controlRadius).strokeBorder(Color.woodInk, lineWidth: TW.chipLine))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(s.text)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("name-suggest-\(i)")
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel(NamePickerModel.orTake)
  }
}

/// A word's sheet (the web's `openWords`): "Choose a tree" and DONE, "Your name: Brave
/// Birch", then every word that slot can take, grouped by theme with a hairline between
/// groups, the current word ink. A pick changes the name and closes the sheet.
struct NameWordSheet: View {
  let picker: NamePickerModel
  let slot: Int
  let done: () -> Void
  var body: some View {
    let current = picker.parts.words.indices.contains(slot) ? picker.parts.words[slot] : nil
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .firstTextBaseline) {
        Text(picker.sheetTitle(slot)).cardTitle(28)
        Spacer(minLength: 8)
        QuietButton(NamePickerModel.doneWord, action: done)
      }
      Text(NamePickerModel.yourName(picker.label, picker.text))
        .font(bodyFont(15, relativeTo: .body)).foregroundStyle(Color.woodInk)
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          let groups = picker.groups(slot)
          ForEach(Array(groups.enumerated()), id: \.element.id) { i, g in
            VStack(alignment: .leading, spacing: 6) {
              Text(g.name).labelStyle().foregroundStyle(Color.woodMuted).accessibilityAddTraits(.isHeader)
              FlowRow(spacing: 6) {
                ForEach(g.words, id: \.self) { w in word(w, on: w == current) }
              }
            }
            .padding(.vertical, 8)
            .overlay(alignment: .top) { if i > 0 { Rule() } }
          }
        }
      }
    }
    .padding(TW.cardPadding)
    .frame(maxHeight: .infinity, alignment: .top)
    .presentationDetents([.medium, .large])
    .presentationBackground(Color.woodPaper)
  }

  private func word(_ w: String, on: Bool) -> some View {
    Button {
      picker.pick(slot, w)
      done()
    } label: {
      Text(w).font(bodyFont(15, .bold, relativeTo: .subheadline))
        .foregroundStyle(on ? Color.woodPaper : Color.woodInk)
        .lineLimit(1)
        .padding(.horizontal, 10)
        .frame(minHeight: TW.touch)
        .background(on ? Color.woodInk : Color.woodField, in: RoundedRectangle(cornerRadius: TW.controlRadius))
        .overlay(RoundedRectangle(cornerRadius: TW.controlRadius).strokeBorder(Color.woodInk, lineWidth: TW.chipLine))
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(w)
    .accessibilityAddTraits(on ? .isSelected : [])
  }
}

/// The Settings card's words (the web's SETTINGS_TEXT).
enum SettingsWords {
  static let title = "Settings"
  /// Signed in, Settings is a section of the profile (the web's profileTitle).
  static let profileTitle = "Your profile"
  static let section = "Settings"
  static let kept = "Kept on this device. The match options are on each match's card."
}

/// The words of the You row (the web's SETTINGS_TEXT).
enum YouWords {
  /// Under a signed-in player's name, where a guest's would be changed.
  static let fromProfile = "From your profile."
  /// Under a guest's name where it is shown, not picked (Jamie, 2026-12-10: a guest
  /// changes their name only in Settings).
  static let inSettings = "Change your name in Settings."
  static let settings = "SETTINGS"
}

/// The You row of a set-up screen (the solo card, the lobby, the welcome card; the web's
/// youRow, #395 and #399). Signed in with a profile: the profile's name, plain, and "From
/// your profile." (it changes only with EDIT PROFILE). A guest: the device's generated
/// name, plain, with SETTINGS beside it and "Change your name in Settings.": no CHANGE and
/// no picker here. There is no level for the player to set: from engine 0.13 every person
/// throws on one meter and a level is the computer's alone.
struct PlayerLine: View {
  let model: GameModel
  var size: CGFloat = 26
  var body: some View {
    if let profile = model.profileName {
      YouName(text: profile, note: YouWords.fromProfile, size: size, settings: nil)
    } else {
      YouName(text: model.name, note: YouWords.inSettings, size: size, settings: model.openSettings)
    }
  }
}

/// A name as plain text (never picked here), the line under it, and SETTINGS where a guest
/// changes it.
struct YouName: View {
  let text: String
  let note: String
  var size: CGFloat = 26
  var settings: (() -> Void)?
  @Environment(\.dynamicTypeSize) private var type
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      if type >= .accessibility3 {
        VStack(alignment: .leading, spacing: 8) { name; button }
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 10) {
            name
            Spacer(minLength: 4)
            button
          }
          VStack(alignment: .leading, spacing: 8) { name; button }
        }
      }
      Text(note).helperText()
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel("Your name")
  }

  private var name: some View {
    Text(text).font(displayFont(size, relativeTo: .title2)).foregroundStyle(Color.woodInk)
      .lineLimit(type >= .accessibility3 ? nil : 1).minimumScaleFactor(0.6)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityIdentifier("you-name")
  }

  @ViewBuilder private var button: some View {
    if let settings {
      Button(YouWords.settings, action: settings).buttonStyle(WoodButton())
        .lineLimit(1).fixedSize()
        .accessibilityHint("Change your name in Settings")
        .accessibilityIdentifier("you-settings")
    }
  }
}

/// Settings: the device's own choices in one place (the owner's scopes: name,
/// sound, haptics, hollers; and the app's icon), reached from home, a set-up
/// screen's line, the match and pitch menus and the practice menu. Nothing about one game is here: those
/// are the game's options (the solo options, the practice menu, the lobby). The 1.0
/// design: the name picker (2.1.2, the Names board), Sound, Haptics, one muted line,
/// the version at the foot and DONE, go, at the bottom right. The Meter and Meter side
/// rows went with the timed throw, the one throw (the owner, 2026-12-03).
/// App icon follows them: the home screen's icon, a tile per scene's king (the owner's
/// direction, 2026-11-22).
struct SettingsCard: View {
  @Bindable var model: GameModel
  @State private var icon = AppIconChoice()
  /// The account's rows are busy (the page's right column).
  @State private var busy = false
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.screenGeometry) private var screen
  var body: some View {
    if screen.columns, model.account.isOn, model.settingsIsPage {
      page
    } else {
      card
    }
  }

  /// Signed in (Jamie, 2026-12-10: "settings probably should just be a section inside of
  /// your profile"; the web's settingsCard): the card is "Your profile", the account's rows
  /// first, then a "Settings" heading over the device's rows, with no name row. Signed
  /// out: "Settings", the device's rows with the guest's name, then the account's rows
  /// (SIGN IN) under a rule.
  private var profiled: Bool { model.account.isOn && model.account.signedIn }
  private var title: String { profiled ? SettingsWords.profileTitle : SettingsWords.title }

  private var card: some View {
    let footInRows = FootInRows.at(type, wide: screen.wide)
    return CardScreen(width: 420) {
      VStack(alignment: .leading, spacing: 10) {
        Text(title).cardTitle().accessibilityIdentifier("settings-title")
        if profiled {
          AccountRows(model: model, busy: $busy).disabled(busy)
          Rule().padding(.top, 4)
          section
          deviceRows()
        } else {
          deviceRows()
          if model.account.isOn {
            Rule().padding(.top, 4)
            AccountRows(model: model, busy: $busy).disabled(busy)
          }
        }
        if footInRows, let label = model.pitch?.versionLabel { VersionFooter(label: label) }
      }
    } buttons: {
      footer(versionInRow: !footInRows)
    }
  }

  /// Settings from home in a window at least 1100 by 600, with accounts on (2.1.2, the
  /// Desktop board's profile page; the web's `.settings-cols`): a guest's device rows at
  /// the left and the account at the right; signed in, the profile at the left and its
  /// Settings at the right. DONE at the foot. Over a match it stays the card, as the web's
  /// does.
  private var page: some View {
    ColumnsCard(split: .settings, title: title) {
      if profiled {
        AccountRows(model: model, busy: $busy).disabled(busy)
      } else {
        deviceRows()
      }
    } side: {
      if profiled {
        section
        deviceRows()
      } else {
        Text(AccountText.section).font(displayFont(26, relativeTo: .title2)).foregroundStyle(Color.woodInk)
          .accessibilityAddTraits(.isHeader)
        AccountRows(model: model, busy: $busy).disabled(busy)
      }
    } buttons: {
      footer(versionInRow: true)
    }
  }

  /// The "Settings" heading inside the profile.
  private var section: some View {
    Text(SettingsWords.section).font(displayFont(26, relativeTo: .title2)).foregroundStyle(Color.woodInk)
      .accessibilityAddTraits(.isHeader).accessibilityIdentifier("settings-heading")
  }

  /// The device's own rows: the muted line, a guest's name, Sound, Haptics, Hollers and
  /// the app icon.
  @ViewBuilder private func deviceRows() -> some View {
    // the web's one muted line (its src/ui/settings.js)
    Text(SettingsWords.kept).helperText()
    if model.profileName == nil, let picker = model.namePicker {
      // the name picker as it is (2.1.2, the Names board; the web's settings-name-row),
      // for a guest only: signed in with a profile, the name is the profile's (#395)
      Text("Your name").labelStyle().accessibilityHidden(true)
      NamePickerView(picker: picker, size: 30)
    }
    Rule().padding(.top, 4)
    FeedbackSettings(feedback: model.feedback)
    // Hollers on a shared pitch (the Hollers board; the web's settings.js): off, none
    // sent or shown on this device
    FormRow(HollerWords.setting) { full in
      Segmented(onOff: HollerWords.setting, value: $model.hollers, full: full)
    }
    if icon.available {
      Rule()
      AppIconSettings(choice: icon)
    }
  }

  private func footer(versionInRow: Bool) -> some View {
    ButtonRow {
      if versionInRow, let label = model.pitch?.versionLabel { VersionFooter(label: label) }
    } trailing: {
      Button {
        model.screen = model.settingsReturn
      } label: {
        Text("DONE").frame(minWidth: 96)
      }
      .buttonStyle(WoodButton(accent: true))
    }
  }
}

/// The way to Settings from a menu card.
struct SettingsButton: View {
  let model: GameModel
  var body: some View {
    Button(action: model.openSettings) {
      Text("SETTINGS").frame(maxWidth: .infinity)
    }
    .accessibilityHint("Your name, sound, haptics, hollers and app icon")
  }
}

