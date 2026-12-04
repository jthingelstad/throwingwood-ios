import KubbRenderer
import SwiftUI

// A scene skin's paint as a SwiftUI colour. The iPhone app has the same in its Skin.swift;
// the pitch display's shared views (PitchDisplay/) use whichever app's copy they are built in.
extension Color {
  init(_ p: SkinPaint) { self.init(.sRGB, red: p.r, green: p.g, blue: p.b, opacity: p.a) }
}
