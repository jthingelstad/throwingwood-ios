import KubbPitch
import SwiftUI
import UIKit

/// A tag, small under its name, with COPY (Throwing Wood 3.0; the web's
/// src/ui/tag-line.js): every player, lasting pitch and kept game shows its tag. Quiet on
/// purpose: the name is what a player reads first, the tag is for finding and sharing.
/// Nothing for no tag (a Quick Pitch, a guest, a bot). COPY puts the tag on the
/// pasteboard and says COPIED for a moment.
struct TagLine: View {
  let tag: String?
  var id = "tag-line"
  @State private var copied = false
  @State private var timer: Task<Void, Never>?

  var body: some View {
    if let shown = Tags.read(tag) {
      HStack(spacing: 6) {
        Text(shown).font(.system(size: 14, weight: .medium, design: .monospaced))
          .foregroundStyle(Color.woodMuted)
          .textSelection(.enabled)
          .accessibilityIdentifier(id)
        Button {
          UIPasteboard.general.string = shown
          copied = true
          timer?.cancel()
          timer = Task {
            try? await Task.sleep(for: Tags.copiedFor)
            if !Task.isCancelled { copied = false }
          }
        } label: {
          Text(copied ? Tags.copied : Tags.copy).font(bodyFont(14, .bold, relativeTo: .subheadline))
            .underline(true, color: .woodInk).foregroundStyle(Color.woodInk)
            .lineLimit(1).fixedSize()
            .padding(.horizontal, 4).frame(minWidth: TW.touch, minHeight: TW.touch).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(copied ? Tags.copied : Tags.copyLabel(shown))
        .accessibilityIdentifier("\(id)-copy")
      }
      .frame(minHeight: TW.touch)
      .onDisappear { timer?.cancel() }
    }
  }
}
