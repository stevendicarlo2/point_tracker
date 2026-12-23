import Shared
import SwiftUI

struct PlayerSearchRows<Results: View>: View {
    @Binding var query: String
    let hasMatches: Bool
    @ViewBuilder let results: () -> Results

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search players", text: $query)
                .autocorrectionDisabled()
                .submitLabel(.search)
        }
        if hasMatches {
            results()
        } else {
            Text("No players match \"\(query.trimmingCharacters(in: .whitespacesAndNewlines))\"")
                .foregroundStyle(.secondary)
        }
    }
}

struct PlayerPickerRow: View {
    let name: String
    let color: PlayerColor
    var isSelected = false
    var isSuggestion = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                PlayerColorDot(color: color)
                Text(name)
                Spacer()
                if isSuggestion {
                    Image(systemName: "plus.circle")
                        .foregroundStyle(.secondary)
                } else if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.accentColor)
                }
            }
        }
        .tint(.primary)
        .accessibilityLabel(isSuggestion ? Text("Add \(name)") : Text(name))
        .accessibilityIdentifier(isSuggestion ? "suggestion-\(name)" : name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
