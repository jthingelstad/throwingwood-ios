import KubbPitch
import KubbRenderer
import SwiftUI

/// About this pitch, in its lobby (2.1, the web's src/ui/pitch-place.js, its words; 2.1.2
/// the web's #340 and the canvas's Lobby board): the place's name, Who can find it (the
/// host's to pick, everyone else's to read), FOLLOW, and for a signed-in player SET ITS
/// PLACE (a pitch from before 3.0's record): where it is (USE MY LOCATION, or a town from
/// the city search, whose point it takes). The card shows no name (web #408: nothing is
/// spun to show); the api still needs one for the listing, so one is spun from the scene's
/// words and sent unseen, and the api answers it as none. The api takes a place
/// only from the pitch's maker, proved by the maker's member key
/// (`PitchClient.makerProof`; the key never leaves the device). A house pitch has no place
/// to set and no choice: it is always open. Shown only while accounts and
/// `social.pitches` are on; then the lobby's own Who can join row gives way to it.
struct PitchPlacePanel: View {
  let model: GameModel, online: OnlinePitch
  @State private var place: PitchPlace?
  @State private var editing = false
  @State private var name: String?
  @State private var point: PitchPoint?
  @State private var whereSaid = ""
  /// Open, nearby asked for before the pitch had a place: SAVE lists it.
  @State private var wantNearby = false
  /// The place was read (none is an answer too): a visibility change waits for it.
  @State private var placeKnown = false
  /// Reads and writes of the place, counted: a read overtaken by a newer one is dropped.
  @State private var placeSeq = 0
  /// One write at a time, visibility choices and SAVE alike.
  @State private var writes: Task<Void, Never>?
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
      visibility
      // the PIN, under Who can find it (2.1.2, the web's pin.js): the host's to set
      PinRow(model: model, online: online)
      // FOLLOW (PushAlerts.swift): signed in only
      WatchPitchButton(model: model, code: code)
      if editing {
        editor
      } else if signedIn, !online.pitchFixed {
        // 3.0: a pitch's place is its record's, set when it was made
        Button(PlaceWords.edit) { edit() }.buttonStyle(WoodButton())
      }
      if !said.isEmpty { Text(said).font(bodyFont(15, .bold)).fixedSize(horizontal: false, vertical: true) }
    }
    .task(id: code) { await refresh() }
  }

  /// Who can find it: a segmented bar for the host, its words for everyone else, and its
  /// line under it.
  @ViewBuilder private var visibility: some View {
    let value = PitchVisibility.of(open: online.isOpen, place: place)
    FormRow(PlaceWords.visTitle) { full in
      // 3.0: who can find it is the pitch's, fixed when it was made
      if online.isHost, !online.pitchFixed {
        Segmented(
          label: PlaceWords.visTitle, choices: PitchVisibility.allCases.map { ($0, $0.words) },
          value: Binding(get: { value }, set: { v in queue { await pick(v) } }), full: full)
      } else {
        Text(value.words).font(bodyFont(15, .bold))
      }
    }
    .accessibilityIdentifier("pitch-visibility")
    Text(value.note).helperText()
  }

  @ViewBuilder private var editor: some View {
    Text(PlaceWords.lead).helperText()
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
    HStack {
      QuietButton(PlaceWords.cancel) {
        wantNearby = false
        editing = false
      }
      Spacer()
      Button(PlaceWords.save) { submit() }.buttonStyle(WoodButton(accent: true)).disabled(busy)
    }
  }

  /// Only the newest look counts: a read a later read or write overtook is dropped, so a
  /// slow first look never undoes a listing written since.
  private func refresh() async {
    placeSeq += 1
    let mine = placeSeq
    do {
      let got = try await model.account.api.place(code: code)
      if mine == placeSeq {
        place = got
        placeKnown = true
      }
    } catch {
      // not known: the last place read stays, and a visibility change looks again
      if mine == placeSeq { placeKnown = false }
    }
  }

  /// Each write waits for the one before and reads the place it left (never Invite only
  /// over a late listing).
  private func queue(_ work: @escaping @MainActor () async -> Void) {
    let before = writes
    writes = Task { @MainActor in
      await before?.value
      await work()
    }
  }

  /// The web's pickVisibility: Open, nearby opens the pitch first and lists its place
  /// (the place editor first when it has none); Invite only and Open take a listing off
  /// first, then set the document.
  private func pick(_ v: PitchVisibility) async {
    said = ""
    busy = true
    defer { busy = false }
    do {
      if v == .nearby && !signedIn {
        said = PlaceWords.visSignIn
        return
      }
      // whether it is listed now, read before anything changes; plain Open hides
      // nothing, so it goes ahead without the api
      if !placeKnown && v != .open { await refresh() }
      if !placeKnown && v != .open {
        said = PlaceWords.visUnknown
        return
      }
      // a choice made now replaces one waiting on the place editor
      wantNearby = false
      if v == .nearby {
        try await setOpen(true)
        if place?.point == nil {
          wantNearby = true
          edit()
          return
        }
        try await setListed(true)
      } else {
        // off the nearby list first, where this member made the place (its point is told
        // only to its maker); a host who did not still sets who can join, as before 2.1.2,
        // and the listing stays its maker's
        if placeKnown, place?.point != nil { try await setListed(false) }
        try await setOpen(v == .open)
      }
    } catch let error as PitchError where error.code == "access" {
      said = PlaceWords.visFailed
    } catch {
      said = PlaceWords.of(error)
    }
  }

  /// The document open or invite only: done once the pitch reads it back.
  private func setOpen(_ open: Bool) async throws {
    if online.isOpen == open { return }
    try await online.access(open: open)
    for _ in 0..<20 where online.isOpen != open { try? await Task.sleep(for: .milliseconds(100)) }
    if online.isOpen != open { throw PitchError("access") }
  }

  /// The place's listing to match: the maker's own write (proved as SAVE is).
  private func setListed(_ on: Bool) async throws {
    guard let current = place, current.listed != on else { return }
    // where it is is told only to its maker: without it the api would refuse anyway
    guard let point = current.point else { throw PitchError("not-maker") }
    // the api answers a spun name as none (web #408), and a listing needs one: spun unseen
    guard let name = current.name ?? spun(before: nil) else { throw PitchError("bad-name") }
    let proof = current.mine ? nil : online.pitch.makerProof()
    place = try await model.account.api.setPlace(
      code: code, name: name, scene: current.scene ?? scene, point: point, listed: on, proof: proof)
    placeKnown = true
    placeSeq += 1
  }

  private var scene: String { place?.scene ?? online.lobbyScene }

  private func edit() {
    said = ""
    name = place?.name ?? spun(before: nil)
    point = place?.point
    whereSaid = point != nil ? PlaceWords.hereSet : ""
    town = nil
    search = ""
    found = []
    editing = true
  }

  /// The listing's unseen name: a pitch from before 3.0 needs one the game makes.
  private func spun(before: String?) -> String? {
    PitchNaming.spinNew(online.controller.engines.newest, scene: scene, before: before, seed: Names.randomSeed)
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
    queue {
      defer { busy = false }
      do {
        // listed is Who can find it's, read when this write's turn comes: Open, nearby
        // (or asked for just now and not changed since)
        let listed = online.isOpen && (wantNearby || place?.listed == true)
        let proof = place?.mine == true ? nil : online.pitch.makerProof()
        place = try await model.account.api.setPlace(
          code: code, name: name, scene: scene, point: point, listed: listed, proof: proof)
        placeKnown = true
        placeSeq += 1
        said = PlaceWords.saved
        wantNearby = false
        editing = false
      } catch {
        said = PlaceWords.of(error)
      }
    }
  }
}
