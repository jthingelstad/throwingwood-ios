import Foundation
import KubbEngine

/// A scene this particular engine explicitly retired. Only the engine's option
/// card supplies the message. An older engine can still accept the same scene.
public struct SceneUnavailable: Error, Equatable, Sendable {
  public let message: String

  @MainActor public static func inSnapshot(_ snapshot: String, on engine: Engine) -> Self? {
    guard let scene = (try? JSONNode.parse(snapshot))?["opts"]?["scene"]?.string,
      let reply = try? engine.call("pitch.optionRows", json: JS.object([("scene", .string(scene))]).ascii),
      let message = (try? JSONNode.parse(reply))?["value"]?["unavailable"]?.string
    else { return nil }
    return Self(message: message)
  }
}
