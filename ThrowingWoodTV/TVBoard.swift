import KubbRenderer
import SwiftUI
import UIKit

/// The pitch, full screen: the board (or a replay) drawn by the kit's renderer, the same
/// Core Graphics picture the iPhone draws, at 1080p. A display link moves the match on;
/// the picture is drawn again only when something changed.
struct TVBoard: UIViewRepresentable {
  let model: TVModel
  func makeUIView(context: Context) -> TVBoardView { TVBoardView(model: model) }
  func updateUIView(_ view: TVBoardView, context: Context) { view.setNeedsDisplay() }
}

@MainActor final class TVBoardView: UIView {
  private let model: TVModel
  private var link: CADisplayLink?
  private var previous: CFTimeInterval?
  /// The ink-and-paper scenes draw sharp at 1x; a 4K TV scales the 1080p picture up.
  private static let scale: CGFloat = 1

  init(model: TVModel) {
    self.model = model
    super.init(frame: .zero)
    isOpaque = true
    backgroundColor = .black
    contentMode = .redraw
    contentScaleFactor = Self.scale
    isUserInteractionEnabled = false
  }
  required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    contentScaleFactor = Self.scale
    link?.invalidate()
    link = nil
    previous = nil
    guard window != nil else { return }
    let l = CADisplayLink(target: self, selector: #selector(step(_:)))
    l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
    l.add(to: .main, forMode: .common)
    link = l
  }

  @objc private func step(_ link: CADisplayLink) {
    let now = link.timestamp
    let dt = min(0.1, previous.map { now - $0 } ?? 1.0 / 60)
    previous = now
    if model.frame(dt, size: bounds.size) { setNeedsDisplay() }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    setNeedsDisplay()
  }

  override func draw(_ rect: CGRect) {
    guard let ctx = UIGraphicsGetCurrentContext(), let board = model.online?.board else { return }
    let reduced = UIAccessibility.isReduceMotionEnabled
    let look = board.scene.look ?? "day"
    // Black & White is one bit: scaled up pixel for pixel, never blended into greys
    let filter: CALayerContentsFilter = SceneID.shown(look) == "bw" ? .nearest : .linear
    if layer.magnificationFilter != filter { layer.magnificationFilter = filter }
    board.useLook(look, reduced: reduced)
    if let replay = model.replay {
      PitchRenderer.draw(in: ctx, size: bounds.size, camera: replay.camera, scene: replay.scene, look: look, reduced: reduced)
    } else {
      PitchRenderer.draw(
        in: ctx, size: bounds.size, camera: board.shownCamera, scene: board.scene, look: look,
        effects: board.effects, time: board.lookTime, reduced: reduced)
    }
  }
}
