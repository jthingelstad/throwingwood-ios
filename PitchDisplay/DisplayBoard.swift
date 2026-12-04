import KubbRenderer
import SwiftUI
import UIKit

/// The pitch, full screen: the board (or a replay) drawn by the kit's renderer, the same
/// Core Graphics picture the iPhone draws, at 1080p. A display link moves the match on;
/// the picture is drawn again only when something changed.
struct DisplayBoard: UIViewRepresentable {
  let model: DisplayModel
  func makeUIView(context: Context) -> DisplayBoardView { DisplayBoardView(model: model) }
  func updateUIView(_ view: DisplayBoardView, context: Context) { view.setNeedsDisplay() }
}

@MainActor final class DisplayBoardView: UIView {
  private let model: DisplayModel
  private var link: CADisplayLink?
  private var previous: CFTimeInterval?
  /// The ink-and-paper scenes draw sharp at 1x on a TV, which scales the 1080p picture up;
  /// an iPad draws at its screen's scale, at most 2, as the iPhone app's board does.
  static func scale(_ window: UIWindow?) -> CGFloat {
    DisplayDevice.isTV ? 1 : min(window?.traitCollection.displayScale ?? 2, 2)
  }

  init(model: DisplayModel) {
    self.model = model
    super.init(frame: .zero)
    isOpaque = true
    backgroundColor = .black
    contentMode = .redraw
    contentScaleFactor = Self.scale(nil)
    isUserInteractionEnabled = false
  }
  required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    contentScaleFactor = Self.scale(window)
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
      PitchRenderer.draw(
        in: ctx, size: bounds.size, camera: replay.camera, scene: replay.scene, look: look, reduced: reduced,
        scenery: true)
    } else {
      PitchRenderer.draw(
        in: ctx, size: bounds.size, camera: board.shownCamera, scene: board.scene, look: look,
        effects: board.effects, time: board.lookTime, reduced: reduced, scenery: true)
    }
  }
}
