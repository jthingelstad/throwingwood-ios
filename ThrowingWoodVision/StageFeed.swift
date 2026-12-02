import KubbRenderer
import simd

extension Game {
  /// What the stage draws this frame: an inspected moment, a replay, or the live pitch.
  /// `swing` is the stroke being drawn back now, for the predicted flight.
  func shown(swing: SpatialSwing?) -> PitchStage.Shown {
    if let i = inspection {
      return .init(pieces: i.pieces, track: i.track, trackTime: i.at)
    }
    if let r = replay {
      return .init(pieces: r.pieces, track: r.track, trackTime: r.time, movingId: r.track.projectileIds.first)
    }
    guard let s = session, kind != nil else { return .init(pieces: []) }
    var shown = PitchStage.Shown(pieces: pieces(of: s))
    let aiming = s.canAim
    if aiming {
      shown.marker = s.spatialMarker
      shown.markerRadius = s.spatialMarkerRadius
      shown.stance = s.spatialStanceSpot
      if let swing, swing.armed {
        shown.guide = s.spatialGuide(draw: swing.draw, finish: swing.finishTrim, course: swing.course)
      } else if let d = chargeDraw {
        shown.guide = d >= 0.12 ? s.spatialGuide(draw: d, finish: 0, course: 0) : []
        shown.charge = (d, s.spatialPlannedDraw)
      }
    }
    if aiming || s.need?.kind == "throw" {
      shown.crossLines = [s.spatialAdvantageZ, s.spatialKidZ].compactMap { $0 }
    }
    shown.ends = s.spatialRaiseEnds
    if let p = s.spatialPunishment { shown.punish = (p.point, p.ok) }
    if s.hasPlayback, let track = lastTrack {
      shown.track = track
      shown.trackTime = s.spatialPlaybackTime
      shown.movingId = track.projectileIds.first
    }
    return shown
  }
}
