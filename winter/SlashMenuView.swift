import SwiftUI

struct SlashMenuView: View {
    let onSelect: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button("Todo") { onSelect("todo") }
            Button("Heading") { onSelect("heading") }
            Button("Quote") { onSelect("quote") }
            Divider()
            Button("Close") { onSelect("close") }
        }
        .buttonStyle(.plain)
        .padding(12)
        .frame(width: 220)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

