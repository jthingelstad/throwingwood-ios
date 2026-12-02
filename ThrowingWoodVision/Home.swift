import KubbEngine
import KubbRenderer
import SwiftUI

/// The first window: a few large choices. Play the computer (a scene, an opponent, go),
/// practice, look at a set, or carry on a kept match.
struct HomeView: View {
  @Bindable var game: Game
  let enter: () -> Void
  let inspectSet: (String) -> Void
  @State private var step: Step = .main
  @State private var scene = "day"
  @State private var level = ""

  enum Step { case main, scene(Purpose), level }
  enum Purpose { case match, practice, set }

  var body: some View {
    VStack(spacing: 28) {
      switch step {
      case .main: main
      case .scene(let purpose): scenes(purpose)
      case .level: levels
      }
    }
    .padding(44)
    .frame(minWidth: 640, minHeight: 520)
    .onAppear {
      game.checkSaved()
      scene = UserDefaults.standard.string(forKey: "vision.scene") ?? "day"
    }
    .alert(game.message ?? "", isPresented: Binding(get: { game.message != nil && game.kind == nil }, set: { if !$0 { game.message = nil } })) {
      Button("OK") { game.message = nil }
    }
  }

  private var main: some View {
    VStack(spacing: 22) {
      VStack(spacing: 6) {
        Text("Kubb").font(.system(size: 26, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
        Text("Throwing Wood").font(.system(size: 56, weight: .heavy, design: .rounded))
      }
      .padding(.bottom, 8)
      if game.canResume {
        big("Resume match", systemImage: "play.fill", prominent: true, id: "resume") {
          game.resume()
          enter()
        }
      }
      big("Play the computer", systemImage: "figure.cricket", prominent: !game.canResume, id: "play-computer") {
        step = .scene(.match)
      }
      HStack(spacing: 18) {
        big("Practice", systemImage: "scope", id: "practice") { step = .scene(.practice) }
        big("Inspect a set", systemImage: "cube.transparent", id: "inspect-set") { step = .scene(.set) }
      }
      Toggle(isOn: $game.holdToThrow) {
        VStack(alignment: .leading, spacing: 2) {
          Text("Throw by holding").font(.headline)
          Text("Look at the target, pinch and hold, let go. For anyone who cannot swing.")
            .font(.callout).foregroundStyle(.secondary)
        }
      }
      .frame(maxWidth: 520)
      .accessibilityIdentifier("hold-setting")
      Text(versionText).font(.footnote).foregroundStyle(.secondary)
    }
  }

  private var versionText: String {
    game.session?.versionLabel.text ?? Game.version
  }

  private func big(_ title: String, systemImage: String, prominent: Bool = false, id: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Label(title, systemImage: systemImage)
        .font(.title2.weight(.semibold))
        .frame(maxWidth: .infinity, minHeight: 64)
    }
    .buttonStyle(.bordered)
    .tint(prominent ? .accentColor : nil)
    .background(prominent ? Color.accentColor.opacity(0.35) : .clear, in: .capsule)
    .frame(maxWidth: 520)
    .accessibilityIdentifier(id)
  }

  private func scenes(_ purpose: Purpose) -> some View {
    VStack(spacing: 22) {
      Text(purpose == .set ? "Which set?" : "Where do you play?").font(.system(size: 40, weight: .bold, design: .rounded))
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 16) {
        ForEach(game.scenes, id: \.id) { s in
          Button {
            scene = s.id
            UserDefaults.standard.set(s.id, forKey: "vision.scene")
            switch purpose {
            case .match: step = .level
            case .practice: game.practice(scene: s.id); enter()
            case .set: inspectSet(s.id); step = .main
            }
          } label: {
            VStack(spacing: 8) {
              SceneSwatch(id: s.id)
              Text(s.name).font(.title3.weight(.semibold))
              if purpose == .set {
                Text(setName(SceneID.kubbs(of: s.id))).font(.callout).foregroundStyle(.secondary)
              }
            }
            .frame(maxWidth: .infinity, minHeight: 118)
          }
          .buttonStyle(.bordered)
          .buttonBorderShape(.roundedRectangle(radius: 22))
          .accessibilityIdentifier("scene-\(s.id)")
          .accessibilityLabel(s.name)
        }
      }
      .frame(maxWidth: 680)
      Button("Back") { step = .main }.font(.title3)
    }
  }

  private var levels: some View {
    VStack(spacing: 22) {
      Text("Who do you play?").font(.system(size: 40, weight: .bold, design: .rounded))
      Text(SceneID.entry(scene).name).font(.title3).foregroundStyle(.secondary)
      ForEach(game.levels, id: \.id) { l in
        big(l.name, systemImage: l.id == "kid" ? "figure.and.child.holdinghands" : "person.fill", id: "level-\(l.id)") {
          game.startMatch(scene: scene, level: l.id)
          enter()
        }
      }
      Text("Kid is a gentle match for children; the rest are the computer's standard.")
        .font(.callout).foregroundStyle(.secondary)
      Button("Back") { step = .scene(.match) }.font(.title3)
    }
  }

  private func setName(_ id: String) -> String {
    ["classic": "Classic set", "usa": "USA set", "sweden": "Sweden set", "minnesota": "Minnesota set",
     "wisconsin": "Wisconsin set", "nasa": "NASA set"][id] ?? id.capitalized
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
      ZStack(alignment: .bottom) {
        Rectangle().fill(Color(id == "neon" ? color(0x0b1219) : id == "night" ? color(SpatialPalette.campingGlow.kubb) : id == "bw" ? .white : color(0xdcb47e)))
        VStack(spacing: 0) {
          ForEach(Array(bands.enumerated()), id: \.offset) { _, b in
            Rectangle().fill(Color(color(b.rgb))).frame(height: CGFloat(b.hi - b.lo) * 34)
          }
          Spacer(minLength: 0)
        }
      }
      .frame(width: 16, height: 34)
      .overlay(Rectangle().strokeBorder(id == "neon" ? Color(color(0xffc94a)) : .black.opacity(id == "bw" ? 1 : 0.25), lineWidth: id == "neon" ? 2 : 1))
    }
    .frame(width: 92, height: 50)
  }
}
