import Shared
import SwiftUI

/// Adds one player to a match in progress: pick a previous player or type a new name.
struct AddPlayerSheet: View {
    let state: MatchState
    /// Each returns false when the player could not be added.
    let onAddExisting: (Int64) -> Bool
    let onAddNew: (String) -> Bool

    @State private var name = ""
    @State private var searchText = ""
    @State private var isAlreadyPlaying = false
    @State private var addFailed = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    PlayerNameEntry(name: $name, onAdd: addNew)
                    ForEach(state.addablePlayerSuggestions(query: name), id: \.id) { player in
                        PlayerPickerRow(name: player.name, color: player.color, isSuggestion: true) {
                            addExisting(player)
                        }
                    }
                } footer: {
                    if isAlreadyPlaying {
                        Text("That player is already in this match.")
                            .foregroundStyle(.red)
                    } else {
                        Text("New players start with no score in earlier rounds.")
                    }
                }

                if !state.addablePlayers.isEmpty {
                    Section("Previous Players") {
                        let shownPlayers = state.addablePlayersMatching(query: searchText)
                        PlayerSearchRows(query: $searchText, hasMatches: !shownPlayers.isEmpty) {
                            ForEach(shownPlayers, id: \.id) { player in
                                PlayerPickerRow(name: player.name, color: player.color) {
                                    addExisting(player)
                                }
                            }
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
            .alert("Couldn't Add Player", isPresented: $addFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("This player or match may no longer be available.")
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func addExisting(_ player: MatchPlayer) {
        if onAddExisting(player.id) {
            dismiss()
        } else {
            addFailed = true
        }
    }

    private func addNew() {
        if onAddNew(name) {
            dismiss()
        } else if !name.trimmingCharacters(in: .whitespaces).isEmpty {
            isAlreadyPlaying = true
        }
    }
}
