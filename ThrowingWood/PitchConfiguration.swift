import KubbPitch

typealias PitchConfiguration = PitchEndpoints

extension PitchEndpoints {
  @MainActor static var client: PitchAPI { PitchAPI(base: api, appVersion: GameModel.version) }
}
