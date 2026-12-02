#if os(visionOS)
import RealityKit

/// What stands round a life-size pitch, in its fixed Team A frame: Camping's clearing of
/// pines and the Tournament's live neighbouring pitches (their own engine on their own
/// queue, never under Reduce Motion: `TournamentNeighbours`), with their quiet, far knocks.
/// The headset app's way to the kit's scenery; it adds nothing to a throw.
@MainActor public final class SpatialScenery {
  public let root = Entity()
  private var look: String?
  private var clearing: Entity?
  private var tournament: SpatialTournament?
  private var knocks: [AudioFileResource] = []

  public init() { root.name = "Scenery" }

  /// The wood knocks the neighbours play.
  public func use(knocks: [AudioFileResource]) { self.knocks = knocks }

  /// Once a frame while the match or practice shows at life size.
  public func tick(session: PitchSession, dt: Double) {
    let shown = SceneID.shown(session.scene.look)
    if shown != look {
      look = shown
      clearing?.removeFromParent()
      clearing = nil
      if shown == "night", let forest = try? SpatialCamping.clearing() {
        root.addChild(forest)
        clearing = forest
      }
    }
    guard shown == "tournament" else { closeTournament(); return }
    if tournament == nil {
      let field = SpatialTournament()
      root.addChild(field.root)
      tournament = field
    }
    tournament?.tick(session: session, dt: dt) { [weak self] source, sound in
      guard let self, let take = knocks.randomElement() else { return }
      tournament?.play(on: source, sound: sound, take: take)
    }
  }

  /// The player's own knock: the neighbours fall quiet round it.
  public func hush() { tournament?.stopSounds() }

  public func closeTournament() {
    tournament?.close()
    tournament = nil
  }

  /// Everything off (the space closing, the app in the background).
  public func close() {
    closeTournament()
    clearing?.removeFromParent()
    clearing = nil
    look = nil
  }
}
#endif
