import Shared
import SwiftUI

/// Adds one player to a match in progress: pick a previous player or type a new name.
struct AddPlayerSheet: View {
    let players: [MatchPlayer]
    /// Each returns false when the player could not be added (blank, or already playing).
    let onAddExisting: (Int64) -> Bool
    let onAddNew: (String) -> Bool

    @State private var name = ""
    @State private var isAlreadyPlaying = false
    @FocusState private var isNameFieldFocused: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        TextField("New player", text: $name)
                            .focused($isNameFieldFocused)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.words)
                            .submitLabel(.done)
                            .onSubmit(addNew)
                        Button("Add", action: addNew)
                            .buttonStyle(.borderedProminent)
                            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } footer: {
                    if isAlreadyPlaying {
                        Text("That player is already in this match.")
                            .foregroundStyle(.red)
                    } else {
                        Text("New players start with no score in earlier rounds.")
                    }
                }

                if !players.isEmpty {
                    Section("Previous Players") {
                        ForEach(players, id: \.id) { player in
                            Button {
                                if onAddExisting(player.id) { dismiss() }
                            } label: {
                                HStack {
                                    PlayerColorDot(color: player.color)
                                    Text(player.name)
                                }
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                }
            }
            .navigationTitle("Add Player")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onChange(of: name) { isAlreadyPlaying = false }
        }
        .presentationDetents([.medium, .large])
    }

    private func addNew() {
        if onAddNew(name) {
            dismiss()
        } else if !name.trimmingCharacters(in: .whitespaces).isEmpty {
            isAlreadyPlaying = true
            isNameFieldFocused = true
        }
    }
}
