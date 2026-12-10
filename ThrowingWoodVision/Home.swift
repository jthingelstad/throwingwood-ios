import KubbEngine
import KubbPitch
import KubbRenderer
import SwiftUI

/// The first window: the scene, always in view, and a few large choices that act on it.
/// Play the computer (then the opponent), practise, look at the scene's set, or carry on a kept match.
struct HomeView: View {
  @Bindable var game: Game
  let enter: () -> Void
  let inspectSet: (String) -> Void
  @State private var choosingLevel = false
  @Environment(\.openURL) private var openURL
  @Environment(\.scenePhase) private var phase

  var body: some View {
    VStack(spacing: 28) {
      if choosingLevel { levels } else { main }
    }
    .padding(44)
    .frame(minWidth: 640, minHeight: 520)
    .onAppear {
      choosingLevel = false
      game.checkSaved()
      game.checkForUpdate()
    }
    .onChange(of: phase) { _, now in
      if now == .active { game.checkForUpdate() }
    }
    .alert(game.message ?? "", isPresented: Binding(get: { game.message != nil && game.kind == nil }, set: { if !$0 { game.message = nil } })) {
      Button("OK") { game.message = nil }
    }
  }

  private var main: some View {
    VStack(spacing: 26) {
      VStack(spacing: 6) {
        Text("Kubb").font(.system(size: 26, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
        Text("Throwing Wood").font(.system(size: 56, weight: .heavy, design: .rounded))
      }
      HStack(alignment: .top, spacing: 40) {
        scenes
        VStack(spacing: 18) {
          if game.canResume {
            big("Resume your match on \(game.resumeScene)", systemImage: "play.fill", prominent: true, id: "resume") {
              game.resume()
              enter()
            }
          }
          big("Play a bot", systemImage: "figure.cricket", prominent: !game.canResume, id: "play-computer") {
            choosingLevel = true
          }
          HStack(spacing: 18) {
            big("Practice", systemImage: "scope", id: "practice") {
              game.practice(scene: game.scene)
              enter()
            }
            big("Inspect a set", systemImage: "cube.transparent", id: "inspect-set") { inspectSet(game.scene) }
          }
          if game.update != .current {
            // a newer version is in the App Store: one quiet line, never in the way of play
            HStack(spacing: 14) {
              Text(UpdateWords.available).font(.headline)
              Button(UpdateWords.button) { openURL(PitchEndpoints.appStore) }
                .accessibilityHint(UpdateWords.hint)
                .accessibilityIdentifier("update")
            }
          }
          if let text = game.announcement {
            // versions.json's line, plain text, under the update line, until it is closed
            HStack(alignment: .firstTextBaseline, spacing: 12) {
              Text(verbatim: text).font(.callout).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
              Button(UpdateWords.closeAnnouncement, systemImage: "xmark", action: game.closeAnnouncement)
                .labelStyle(.iconOnly)
                .accessibilityIdentifier("close-announcement")
            }
          }
          Text(versionText).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(width: 440)
      }
    }
  }

  /// The nine scenes, three rows of three, the chosen one marked. A scene is its ground,
  /// its set and its sounds.
  private var scenes: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Scene").font(.title2.weight(.bold))
        .accessibilityAddTraits(.isHeader)
      // scene first's three labelled rows, easy to hard (the Scenes board; SceneWords)
      ForEach(sceneRows, id: \.word) { row in
        Text(row.word).font(.headline).foregroundStyle(.secondary)
          .accessibilityAddTraits(.isHeader)
      LazyVGrid(columns: Array(repeating: GridItem(.fixed(132), spacing: 12), count: 3), spacing: 12) {
        ForEach(row.scenes, id: \.id) { s in
          let chosen = s.id == game.scene
          Button {
            game.scene = s.id
          } label: {
            VStack(spacing: 6) {
              SceneSwatch(id: s.id)
              Text(s.name).font(.headline).lineLimit(1).minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, minHeight: 96)
          }
          .buttonStyle(.bordered)
          .buttonBorderShape(.roundedRectangle(radius: 20))
          .tint(chosen ? .accentColor : nil)
          .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(chosen ? Color.white : .clear, lineWidth: 3))
          .accessibilityIdentifier("scene-\(s.id)")
          .accessibilityLabel(s.name)
          .accessibilityAddTraits(chosen ? .isSelected : [])
        }
      }
      .frame(width: 3 * 132 + 2 * 12)
      }
      // the chosen scene's line: "Snow, Demanding. A pitch that is different at the end
      // of the match from the start."
      Text(SceneWords.line(game.scene, SceneID.entry(game.scene).name))
        .font(.callout).foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 3 * 132 + 2 * 12, alignment: .leading)
        .accessibilityIdentifier("scene-line")
    }
  }

  /// The engine's scenes in the picker's rows (Everyday, Demanding, Unreal); a scene in
  /// none of them goes in a last row of its own.
  private var sceneRows: [(word: String, scenes: [(id: String, name: String)])] {
    let all = game.scenes
    var rows = SceneWords.groups.map { g in
      (word: g.word, scenes: all.filter { s in SceneID.catalogue.first { $0.id == s.id }?.group == g.id })
    }
    let placed = Set(rows.flatMap { $0.scenes.map(\.id) })
    let rest = all.filter { !placed.contains($0.id) }
    if !rest.isEmpty { rows.append((word: "", scenes: rest)) }
    return rows.filter { !$0.scenes.isEmpty }
  }

  private var versionText: String {
    game.session?.versionLabel.text ?? Game.version
  }

  private func big(_ title: String, systemImage: String, prominent: Bool = false, id: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Label(title, systemImage: systemImage)
        .font(.title2.weight(.semibold))
        .lineLimit(1).minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, minHeight: 64)
    }
    .buttonStyle(.bordered)
    .tint(prominent ? .accentColor : nil)
    .background(prominent ? Color.accentColor.opacity(0.35) : .clear, in: .capsule)
    .frame(maxWidth: 520)
    .accessibilityIdentifier(id)
  }

  private var levels: some View {
    VStack(spacing: 22) {
      Text("Who do you play?").font(.system(size: 40, weight: .bold, design: .rounded))
      Text(SceneID.entry(game.scene).name).font(.title3).foregroundStyle(.secondary)
        .accessibilityIdentifier("level-scene")
      ForEach(game.levels, id: \.id) { l in
        big(l.name, systemImage: "person.fill", id: "level-\(l.id)") {
          game.startMatch(scene: game.scene, level: l.id)
          enter()
        }
      }
      Text("The bot plays at its standard.")
        .font(.callout).foregroundStyle(.secondary)
      Button("Back") { choosingLevel = false }.font(.title3)
    }
    .frame(maxWidth: 520)
  }
}

/// A scene's ground and its kubb's paint, as a small swatch.
struct SceneSwatch: View {
  let id: String
  var body: some View {
    let e = SceneID.entry(id)
    let g = SpatialPalette.ground(look: id, surface: e.surface)
    let bands = SpatialPalette.bands(set: e.set)
    ZStack {
      RoundedRectangle(cornerRadius: 10).fill(Color(color(g.pitch)))
      RoundedRectangle(cornerRadius: 10).strokeBorder(Color(color(g.line)).opacity(0.8), lineWidth: 2)
      ZStack(alignment: .top) {
        Rectangle().fill(Color(id == "neon" ? color(0x0b1219) : id == "night" ? color(SpatialPalette.campingGlow.kubb) : id == "bw" ? .white : color(0xdcb47e)))
        ForEach(Array(bands.enumerated()), id: \.offset) { _, b in
          Rectangle().fill(Color(color(b.rgb)))
            .frame(height: CGFloat(b.hi - b.lo) * 34)
            .offset(y: CGFloat(1 - b.hi) * 34)
        }
      }
      .frame(width: 16, height: 34)
      .overlay(Rectangle().strokeBorder(id == "neon" ? Color(color(0xffc94a)) : .black.opacity(id == "bw" ? 1 : 0.25), lineWidth: id == "neon" ? 2 : 1))
    }
    .frame(width: 92, height: 50)
  }
}
