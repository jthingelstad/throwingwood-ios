import CoreGraphics
import Foundation

/// The Apple TV's layered icon and its Top Shelf picture (docs/TVOS.md "Icon and Top
/// Shelf"): the same king, Park and camera as the iPhone's icon (`AppIconArt`), laid out
/// wide. `make-app-icons --tvos` writes them into ThrowingWoodTV/Assets.xcassets.
extension AppIconArt {
  /// One layer of the tvOS icon, or the Top Shelf picture, `width` by `height` pixels: the
  /// back (`foreground` false) is Park's pitch and sky, opaque; the front is the king
  /// alone on a clear ground, so the focus engine's parallax moves him over the field.
  /// `zoom` above 1 stands the camera farther back (the Top Shelf shows more of the field).
  public static func tvLayer(foreground: Bool, width: Int, height: Int, zoom: Double = 1) -> CGImage? {
    guard let space = CGColorSpace(name: CGColorSpace.sRGB),
      let ctx = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
        bitmapInfo: (foreground ? CGImageAlphaInfo.premultipliedLast : CGImageAlphaInfo.noneSkipLast).rawValue)
    else { return nil }
    let icon = icons[0]
    // the iPhone icon's layout height; as wide as the picture asks
    let size = CGSize(width: layout * Double(width) / Double(height), height: layout)
    ctx.translateBy(x: 0, y: Double(height))
    ctx.scaleBy(x: Double(height) / layout, y: -Double(height) / layout)
    let hidden = Piece(id: "stake", kind: "stake", team: nil, x: 0, y: -50, z: -50, qw: 1, qx: 0, qy: 0, qz: 0)
    let entry = SceneID.entry(icon.scene)
    let scene = PitchScene(
      surface: entry.surface, set: entry.set, items: foreground ? [king, hidden] : [hidden], look: icon.scene)
    let camera = tvCamera(icon, size: size, zoom: zoom)
    if foreground {
      ctx.setLineJoin(.round)
      ctx.setLineCap(.round)
      Painter(ctx: ctx, projection: scene.projection(size, camera)).pieces(scene, paint: .of(SceneID.shown(icon.scene)))
    } else {
      PitchRenderer.draw(in: ctx, size: size, camera: camera, scene: scene)
    }
    return ctx.makeImage()
  }

  /// The icon's camera, `zoom` times as far from the crown (the projection keeps its
  /// centre in the middle of any frame).
  static func tvCamera(_ icon: Icon, size: CGSize, zoom: Double) -> Camera {
    let a = icon.yaw * .pi / 180
    let d = 0.53 * zoom
    let target = V3(king.x, king.y, 0.26)
    let eye = target + V3(sin(a) * d, -cos(a) * d, 0.004)
    return FreeCam.lookAt(
      px: eye.x, py: eye.y, pz: eye.z, tx: target.x, ty: target.y, tz: target.z, f: 1200, cx: 200, cy: 120)
  }
}
