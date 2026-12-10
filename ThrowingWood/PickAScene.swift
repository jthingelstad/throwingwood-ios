import KubbRenderer
import SwiftUI

/// Scene first (Throwing Wood 2.1.2, the canvas's Scenes and Start boards; Jamie,
/// 2026-12-09; the web's src/ui/scene-tiles.js `scenePlate`, `openScenePicker`).

/// A scene's picture as the app's renderer draws it (the tiles' postcard camera), on the
/// scene's own ground and set.
struct ScenePostcard: View {
  let scenery: PitchScene
  let id: String
  var body: some View {
    Canvas { ctx, size in
      ctx.withCGContext { cg in
        PitchRenderer.draw(
          in: cg, size: size, camera: PitchScene.postcard, scene: scenery.dressed(id), look: id, scenery: true)
      }
    }
    .accessibilityHidden(true)
  }
}

/// The scene picked, as a plate (the solo card's top, the lobby's for every player,
/// practice's MENU): its picture, its name, "Demanding · changes as you play", and CHANGE
/// where `change` is given (the lobby's host only, never on a house pitch).
struct ScenePlate: View {
  let scenery: PitchScene
  let id: String
  let name: String
  var change: (() -> Void)? = nil
  @Environment(\.dynamicTypeSize) private var type
  var body: some View {
    let plate = HStack(spacing: 12) {
      ScenePostcard(scenery: scenery, id: id)
        .frame(width: 96, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 4))
      VStack(alignment: .leading, spacing: 0) {
        Text(name).font(bodyFont(18, .bold, relativeTo: .headline)).foregroundStyle(Color.woodInk)
        if let line = SceneWords.plateLine(id) {
          Text(line).font(bodyFont(14, relativeTo: .footnote)).foregroundStyle(Color.woodMuted)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityElement(children: .combine)
      .accessibilityLabel(SceneWords.short(id, name))
    }
    VStack(alignment: .leading, spacing: 8) {
      if type >= .accessibility3 {
        plate
        changeButton
      } else {
        HStack(spacing: 10) {
          plate
          changeButton
        }
      }
    }
    .padding(.vertical, 6)
  }

  @ViewBuilder private var changeButton: some View {
    if let change {
      QuietButton(SceneWords.change, action: change)
        .lineLimit(1).fixedSize()
        .accessibilityLabel(SceneWords.changeScene(name))
        .accessibilityIdentifier("scene-change")
    }
  }
}

/// The scene picker over the screen: "Pick a scene" and CANCEL, the nine tiles in three
/// labelled rows (Everyday, Demanding, Unreal: the engine's own groups, three across at
/// every width), one line about the scene picked, then the go button, named by `go`
/// ("PLAY SNOW" from PLAY A BOT, DONE from a CHANGE). Each tile pressed is `preview`ed
/// (the pitch behind shows it); the go button gives the pick to `pick`, CANCEL gives nil.
struct PickAScene: View {
  let scenery: PitchScene
  let row: MatchOption
  let go: (String) -> String
  let close: (String?) -> Void
  var preview: ((String) -> Void)? = nil
  @State private var picked: String
  init(
    scenery: PitchScene, row: MatchOption, value: String, go: @escaping (String) -> String,
    preview: ((String) -> Void)? = nil, close: @escaping (String?) -> Void
  ) {
    self.scenery = scenery
    self.row = row
    self.go = go
    self.preview = preview
    self.close = close
    _picked = State(initialValue: value)
  }

  var body: some View {
    let name = row.choices.first { $0.first == picked }?.last ?? picked
    CardScreen(width: 640) {
      VStack(alignment: .leading, spacing: 8) {
        HStack(alignment: .firstTextBaseline) {
          Text(SceneWords.pick).cardTitle()
          Spacer(minLength: 8)
          QuietButton(SceneWords.cancel) { close(nil) }
            .accessibilityIdentifier("scene-cancel")
        }
        ForEach(SceneWords.groups, id: \.id) { g in
          let mine = row.scenes(in: g.id)
          if !mine.choices.isEmpty {
            Text(g.word).labelStyle().foregroundStyle(Color.woodInk).accessibilityAddTraits(.isHeader)
            SceneTiles(
              scenery: scenery, row: mine,
              value: Binding(
                get: { picked },
                set: {
                  picked = $0
                  preview?($0)
                }),
              columns: 3)
          }
        }
        Text(SceneWords.line(picked, name))
          .font(bodyFont(15, relativeTo: .body)).foregroundStyle(Color.woodInk)
          .fixedSize(horizontal: false, vertical: true)
          .frame(minHeight: 40, alignment: .topLeading)
          .padding(.top, 4)
          .accessibilityAddTraits(.updatesFrequently)
      }
    } buttons: {
      Button { close(picked) } label: {
        Text(go(name)).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
      }
      .buttonStyle(WoodButton(accent: true))
      .accessibilityIdentifier("scene-go")
    }
    .presentationBackground(.clear)
  }
}

/// A Scene row as a plate with its own picker (the lobby, practice's MENU): CHANGE, where
/// `canChange`, opens the picker named DONE, and DONE sets `value`.
struct SceneChoice: View {
  let scenery: PitchScene
  let row: MatchOption
  @Binding var value: String
  var canChange = true
  @State private var picking = false
  var body: some View {
    ScenePlate(
      scenery: scenery, id: value, name: row.choices.first { $0.first == value }?.last ?? value,
      change: canChange ? { picking = true } : nil)
      .fullScreenCover(isPresented: $picking) {
        PickAScene(scenery: scenery, row: row, value: value, go: { _ in SceneWords.done }) { picked in
          if let picked, picked != value { value = picked }
          picking = false
        }
      }
  }
}
