import Shared
import SwiftUI

struct NewMatchView: View {
    private let onStarted: (Int64) -> Void
    @State private var viewModel: NewMatchViewModel
    @State private var state: NewMatchState
    @State private var newPlayerName = ""
    @FocusState private var isNameFieldFocused: Bool
    @Environment(\.dismiss) private var dismiss

    init(repository: TrackerRepository, gameId: Int64, onStarted: @escaping (Int64) -> Void) {
        self.onStarted = onStarted
        let viewModel = NewMatchViewModel(repository: repository, gameId: gameId)
        _viewModel = State(initialValue: viewModel)
        _state = State(initialValue: viewModel.currentState)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(state.selectedPlayers, id: \.key) { player in
                        Text(player.name)
                    }
                    .onDelete { offsets in
                        offsets.map { state.selectedPlayers[$0].key }.forEach { viewModel.removePlayer(key: $0) }
                        refresh()
                    }
                    HStack {
                        TextField("New player", text: $newPlayerName)
                            .focused($isNameFieldFocused)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.words)
                            .submitLabel(.done)
                            .onSubmit(addPlayer)
                        Button("Add", action: addPlayer)
                            .disabled(newPlayerName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } header: {
                    Text("Players")
                } footer: {
                    Text("Score columns follow this order.")
                }

                if !state.previousPlayers.isEmpty {
                    Section("Previous Players") {
                        ForEach(state.previousPlayers, id: \.id) { option in
                            Button {
                                viewModel.togglePlayer(playerId: option.id)
                                refresh()
                            } label: {
                                HStack {
                                    Text(option.name)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    if option.isSelected {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.tint)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("New Match")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        if let matchId = viewModel.start() {
                            onStarted(matchId.int64Value)
                        }
                    }
                    .disabled(!state.canStart)
                }
            }
        }
    }

    private func addPlayer() {
        if viewModel.addPlayer(name: newPlayerName) {
            newPlayerName = ""
            refresh()
            // Tapping Add can make UIKit commit pending input back into the field after this update; clear again once it settles.
            Task { @MainActor in newPlayerName = "" }
        }
        isNameFieldFocused = true
    }

    private func refresh() {
        state = viewModel.currentState
    }
}
