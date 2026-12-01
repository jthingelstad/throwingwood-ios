import KubbRenderer
import SwiftUI

struct VisionSoloSetup: View {
  let game: PitchSession
  @Binding var selections: [String: String]
  let start: () -> Void
  let back: () -> Void

  var body: some View {
    VStack {
      Text("Play the computer").font(.headline)
      ScrollView {
        VStack(alignment: .leading) {
          ForEach(game.options.cardRows(selections).filter { $0.id != "set" }) { row in
            Picker(row.label, selection: Binding(
              get: { selections[row.id] ?? game.options.defaults[row.id] ?? "" },
              set: { value in
                if row.id == "scene" { selections = game.options.choosing(scene: value, selections) }
                else { selections[row.id] = value }
              })) {
                ForEach(row.choices, id: \.self) { choice in
                  if choice.count >= 2 {
                    Text(choice[1]).tag(choice[0])
                  }
                }
              }
              .pickerStyle(.menu)
              .accessibilityIdentifier("solo-option-" + row.id)
          }
        }
      }.frame(width: 385, height: 195)
      HStack {
        Button("Back", action: back)
        Button("Start solo match", action: start)
      }
    }
  }
}

struct VisionScoreSheet: View {
  let sheet: ScoreSheet
  let back: () -> Void

  var body: some View {
    VStack {
      Text("Score sheet").font(.headline)
      ScrollView {
        Text(sheet.shown.joined(separator: "\n"))
          .font(.system(.body, design: .monospaced))
          .frame(maxWidth: .infinity, alignment: .leading)
          .textSelection(.enabled)
      }.frame(width: 420, height: 210)
      HStack {
        Button("Back to pitch", action: back)
        ShareLink("Share notation", item: sheet.text)
      }
    }
  }
}
