import Foundation
import Testing

@testable import KubbRenderer

/// Every setting lives where its scope says (the owner's sheet, 2026-11-20): the
/// device's (name, sound, haptics, meter and its side, the app icon) together in Settings,
/// reached from home and from inside a match; the game's on the match options (the
/// solo options, the practice menu, the lobby) and nowhere else.
@MainActor struct SettingsScopesTests {
  private func defaults(_ values: [String: String]) -> UserDefaults {
    let name = "player-name-\(UUID().uuidString)"
    let d = UserDefaults(suiteName: name)!
    d.removePersistentDomain(forName: name)
    for (k, v) in values { d.set(v, forKey: k) }
    return d
  }

  // MARK: where each setting is presented (the app's screens)

  private var app: URL {
    URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appending(path: "../../../ThrowingWood").standardized
  }
  private func file(_ name: String) throws -> String {
    try String(contentsOf: app.appending(path: name), encoding: .utf8)
  }
  private func body(_ name: String, _ view: String) throws -> String {
    let text = try file(name)
    let start = try #require(text.range(of: "struct \(view): View"), "\(view) in \(name)")
    let rest = text[start.upperBound...]
    let end = rest.range(of: "\nstruct ")?.lowerBound ?? rest.endIndex
    return String(rest[..<end])
  }

  /// The device's controls (feedback, the app icon, Hollers) are made in one file only,
  /// and Settings has them all. The name is the device's too, picked in its name row in
  /// Settings and in the You row of a set-up screen (the solo card, the lobby), as on the
  /// web; nothing types it.
  @Test func theDevicesSettingsAreTogetherInSettings() throws {
    let controls = ["FeedbackSettings(", "AppIconSettings(", "$model.hollers"]
    let files = try FileManager.default.contentsOfDirectory(atPath: app.path).filter { $0.hasSuffix(".swift") }
    for name in files where name != "Settings.swift" {
      let text = try file(name)
      for c in controls { #expect(!text.contains(c), "\(name) presents \(c) outside Settings") }
      #expect(!text.contains("$model.name"), "\(name) binds the name")
      #expect(!text.contains("model.nameRow"), "\(name) makes the device's name row outside Settings.swift")
    }
    let settings = try body("Settings.swift", "SettingsCard")
    // the name picker as it is (2.1.2, the Names board), a guest's only (3.0: signed in,
    // the profile names the player); the set-up screens show the name plain with SETTINGS
    for c in controls + ["NamePickerView(picker: picker", "model.namePicker", "model.profileName == nil"] {
      #expect(settings.contains(c), "Settings has \(c)")
    }
    let line = try body("Settings.swift", "PlayerLine")
    #expect(!line.contains("NameRowView(") && line.contains("model.openSettings") && line.contains("model.profileName"))
    for name in files where name != "Settings.swift" {
      // the player card's name is picked the same way (Account.swift: the web's card)
      // (read first: #expect's || takes its right side as a closure that cannot throw)
      let source = try file(name)
      #expect(
        name == "Account.swift" || !source.contains("NamePickerView("),
        "\(name) shows the whole name picker outside Settings")
      #expect(!source.contains("model.namePicker"), "\(name) uses the device's picker outside Settings")
    }
    #expect(try body("MatchCards.swift", "MatchOptionsCard").contains("PlayerLine(model: model)"))
    #expect(try body("OnlineCards.swift", "LobbyCard").contains("PlayerLine(model: model)"))
  }

  /// No name is typed anywhere but the one typed-name field (the owner, 2026-11-21; 3.0's
  /// typed names, behind `social.typedNames`, are `TypedNameField`, used by the player card
  /// and the making card alone): the only other text fields are the
  /// pitch code to join, Send feedback's answers, which go privately to the developer, the
  /// sign-in's address and code, Find by tag's tag (3.0), the four-number PIN (the host's in 2.1.2, the making
  /// card's in 3.0), and the town searches
  /// (a city is picked from the api's list, never typed in as it is shown). Each field by its first argument, a literal or not.
  @Test func noNameIsTyped() throws {
    let files = try FileManager.default.contentsOfDirectory(atPath: app.path).filter { $0.hasSuffix(".swift") }
    var fields: [String] = []
    for name in files {
      let text = try file(name)
      for m in text.matches(of: /TextField\(([^,]*),/) { fields.append(String(m.1)) }
      #expect(
        ["TypedNameField.swift", "Account.swift", "MakePitch.swift"].contains(name) || !text.contains("NameField"),
        "\(name) keeps a name field")
    }
    #expect(
      fields.sorted()
        == [
          #""""#, "AccountText.cityPrompt", "AccountText.code", "AccountText.email", "JoinWords.label",
          "PinWords.none", "PinWords.none", "PlaceWords.townPrompt", "PlaceWords.townPrompt",
          "TagWords.findPlaceholder", "TypedWords.placeholder(model.kind)",
        ])
    #expect(try file("ThrowReport.swift").contains(#"TextField("", text: $value"#))
  }

  /// Settings is reached from home and from inside a match: the match and pitch
  /// menus and the practice menu.
  @Test func settingsIsReachedFromHomeAndEveryMatch() throws {
    // home: the settings gear in the masthead's top right corner (Home.swift), off the way
    // to play, and quiet (the owner, 2026-11-27: "The settings button is way too prominent
    // and notable in the top."): the gear alone in the muted colour, no word, border,
    // plate or shadow, its touch target the whole 48 pt square
    #expect(try body("Home.swift", "HomeCard").contains("HomeMasthead(model: model"))
    let masthead = try body("Home.swift", "HomeMasthead")
    #expect(masthead.contains("HomeSettingsButton(action: model.openSettings)"))
    #expect(masthead.contains("HStack(alignment: .top"))
    let gear = try body("Home.swift", "HomeSettingsButton")
    #expect(gear.contains(#".accessibilityLabel("Settings")"#))
    #expect(gear.contains("gearshape.fill") && gear.contains(".foregroundStyle(Color.woodMuted)"))
    #expect(gear.contains(".frame(width: TW.touch, height: TW.touch)") && gear.contains(".contentShape(Rectangle())"))
    for loud in [#"Text("SETTINGS")"#, "strokeBorder", ".background(", "Plate(", ".shadow(", "WoodButton"] {
      #expect(!gear.contains(loud), "the gear keeps \(loud)")
    }
    // the menus' two by two grid (the 1.0 design) holds SETTINGS
    #expect(try body("MatchCards.swift", "MenuGrid").contains("SettingsButton(model: model)"))
    #expect(try body("MatchCards.swift", "MatchMenu").contains("MenuGrid(model: model)"))
    #expect(try body("OnlineCards.swift", "OnlineMenu").contains("MenuGrid(model: model)"))
    // the practice menu is a card of its own (stage 3: its pop-ups became segmented bars)
    #expect(try body("MatchCards.swift", "PracticeMenu").contains("SettingsButton(model: model)"))
    #expect(try file("GameView.swift").contains("model.screen = .practiceMenu"))
  }

  /// The practice menu's own option, Scene, is the game's, from the engine's card: its
  /// plate with CHANGE opening the scene picker (2.1.2, the web's MENU), never a native
  /// pop-up (the 1.0 system's controls). A scene is its surface and set (engine 1.10.0):
  /// no Surface row.
  @Test func thePracticeMenusRowsAreSegmentedBars() throws {
    let menu = try body("MatchCards.swift", "PracticeMenu")
    let view = try file("GameView.swift")
    #expect(menu.contains("options.card(model.practiceScene)"))
    #expect(menu.contains("SceneChoice(") && !menu.contains("setPracticeSurface"))
    #expect(!menu.contains("Picker("))
    #expect(!view.contains("Picker("))
  }

  /// No game setting hides in Settings: the options rows, the scene, the surface and
  /// Raising are the game's.
  @Test func noGameSettingIsInSettings() throws {
    let settings = try body("Settings.swift", "SettingsCard")
    for game in ["selections", "optionRows", "Surface", "practiceScene", "RaisingSetting", "raiseAutomatically", "online.option"] {
      #expect(!settings.contains(game), "Settings holds \(game)")
    }
  }
}
