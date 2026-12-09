import KubbPitch
import KubbRenderer
import SwiftUI

/// A pitch's place, in its lobby (2.1, the web's src/ui/pitch-place.js, its words):
/// everyone sees the place when it has one (its name, listed or not). A signed-in player
/// may SET ITS PLACE: a name from the scene's words (SHUFFLE for another), where it is
/// (USE MY LOCATION, or a town from the city search, whose point it takes), and whether
/// it is listed for Pitches near me. The api takes it only from the pitch's maker, proved
/// by the maker's member key (`PitchClient.makerProof`; the key never leaves the device).
/// A house pitch has no place to set. Shown only while accounts and `social.pitches` are on.
struct PitchPlacePanel: View {
  let model: GameModel, online: OnlinePitch
  @State private var place: PitchPlace?
  @State private var editing = false
  @State private var name: String?
  @State private var point: PitchPoint?
  @State private var whereSaid = ""
  @State private var listed = false
  @State private var search = ""
  @State private var found: [AccountCity] = []
  @State private var town: AccountCity?
  @State private var searching: Task<Void, Never>?
  @State private var said = ""
  @State private var busy = false

  private var code: String { online.link.code }
  private var signedIn: Bool { model.account.signedIn }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(PlaceWords.title).labelStyle()
      Text(PlaceWords.line(place)).font(bodyFont(16, .semibold))
      if editing {
        editor
      } else if signedIn {
        Button(PlaceWords.edit) { edit() }.buttonStyle(WoodButton())
      }
      if !said.isEmpty { Text(said).font(bodyFont(15, .bold)).fixedSize(horizontal: false, vertical: true) }
    }
    .task(id: code) { await refresh() }
  }

  @ViewBuilder private var editor: some View {
    Text(PlaceWords.lead).helperText()
    HStack(spacing: 8) {
      Text(name ?? "").font(displayFont(22, relativeTo: .title3))
      Spacer(minLength: 4)
      Button(PlaceWords.shuffle) { shuffle() }.buttonStyle(WoodButton())
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel(PlaceWords.name)
    Text(PlaceWords.whereLabel).labelStyle()
    Button(PlaceWords.useHere) { useHere() }.buttonStyle(WoodButton()).disabled(busy)
    if !whereSaid.isEmpty { Text(whereSaid).helperText() }
    Text(PlaceWords.orTown).labelStyle()
    if let town {
      HStack {
        Text(town.text).font(bodyFont(16, .bold)).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 4)
        Button("CHANGE") {
          self.town = nil
          search = ""
        }.buttonStyle(WoodButton(side: 10))
      }
    } else {
      TextField(PlaceWords.townPrompt, text: $search)
        .textFieldStyle(.roundedBorder).font(bodyFont(17, relativeTo: .body))
        .textContentType(.addressCity).autocorrectionDisabled()
        .onChange(of: search) { _, text in look(text) }
      ForEach(found) { city in
        Button {
          pick(city)
        } label: {
          Text(city.text).font(bodyFont(16)).foregroundStyle(Color.woodInk)
            .frame(maxWidth: .infinity, minHeight: TW.touch, alignment: .leading)
            .padding(.horizontal, 10)
            .background(Color.woodField, in: RoundedRectangle(cornerRadius: TW.controlRadius))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
      }
    }
    Text(PlaceWords.kept).helperText()
    FormRow(PlaceWords.listedLabel) { full in
      Segmented(
        label: PlaceWords.listedLabel, choices: [(false, PlaceWords.unlisted), (true, PlaceWords.listed)],
        value: $listed, full: full)
    }
    Text(PlaceWords.listedNote).helperText()
    HStack {
      QuietButton(PlaceWords.cancel) { editing = false }
      Spacer()
      Button(PlaceWords.save) { submit() }.buttonStyle(WoodButton(accent: true)).disabled(busy)
    }
  }

  private func refresh() async {
    place = try? await model.account.api.place(code: code)
  }

  private var scene: String { place?.scene ?? online.lobbyScene }

  private func edit() {
    said = ""
    name = place?.name ?? online.pitchName ?? spun(before: nil)
    point = place?.point
    whereSaid = point != nil ? PlaceWords.hereSet : ""
    listed = place?.listed ?? false
    town = nil
    search = ""
    found = []
    editing = true
  }

  private func spun(before: String?) -> String? {
    PitchNaming.spinNew(online.controller.engines.newest, scene: scene, before: before, seed: Names.randomSeed)
  }
  private func shuffle() {
    if let next = spun(before: name) { name = next }
  }

  private func useHere() {
    busy = true
    whereSaid = ""
    Task { @MainActor in
      defer { busy = false }
      do {
        point = try await DeviceLocation.shared.locate()
        town = nil
        whereSaid = PlaceWords.hereSet
      } catch {
        whereSaid = PlaceWords.of(error)
      }
    }
  }

  private func pick(_ city: AccountCity) {
    town = city
    found = []
    point = city.point
    whereSaid = ""
  }

  /// The search, asked a moment after typing stops (as the player card's).
  private func look(_ text: String) {
    searching?.cancel()
    guard text.trimmingCharacters(in: .whitespaces).count >= 2 else {
      found = []
      return
    }
    searching = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(350))
      guard !Task.isCancelled else { return }
      do {
        let places = try await model.account.api.places(text)
        guard !Task.isCancelled else { return }
        found = places
      } catch {
        said = PlaceWords.of(error)
      }
    }
  }

  private func submit() {
    said = ""
    guard let name, let point else {
      said = PlaceWords.byCode["bad-point"] ?? ""
      return
    }
    busy = true
    Task { @MainActor in
      defer { busy = false }
      do {
        let proof = place?.mine == true ? nil : online.pitch.makerProof()
        place = try await model.account.api.setPlace(
          code: code, name: name, scene: scene, point: point, listed: listed, proof: proof)
        said = PlaceWords.saved
        editing = false
      } catch {
        said = PlaceWords.of(error)
      }
    }
  }
}
