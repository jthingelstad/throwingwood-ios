import SwiftUI

/// Kubb: Throwing Wood for Apple TV, a watch-only client of a shared pitch: the TV shows
/// the match and the players throw on their own phones (docs/TVOS.md).
@main
struct ThrowingWoodTVApp: App {
  @State private var model = TVModel()
  @Environment(\.scenePhase) private var phase
  var body: some Scene {
    WindowGroup {
      TVRoot(model: model)
        .onChange(of: phase, initial: true) { _, phase in model.phase(phase) }
    }
  }
}
