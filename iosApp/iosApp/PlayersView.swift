import Shared
import SwiftUI

/// Every player, most matches first. Search by name, add someone before they've played, tap a name to rename, tap the
/// swatch to pick any color, swipe to delete.
/// Deleted players keep their history and are listed, collapsed, at the bottom where they can be restored.
struct PlayersView: View {
    private let viewModel: PlayersViewModel
    @State private var state: PlayersState
    @State private var renaming: PlayerSummary?
    @State private var newName = ""
    /// Title of the alert explaining a rejected name, when one is showing.
    @State private var nameFailure: String?
    @State private var isAdding = false
    @State private var addedName = ""
    @State private var searchText = ""
    @State private var showsDeleted = false
    @State private var editMode: EditMode = .inactive
    @State private var playerToDelete: PlayerSummary?
    @State private var deleteFailed = false
    @State private var conflict: NameConflict?

    init(repository: TrackerRepository) {
        let viewModel = PlayersViewModel(repository: repository)
        self.viewModel = viewModel
        _state = State(initialValue: viewModel.currentState)
    }

    var body: some View {
        // Re-read on every state change, narrowed to the search.
        let shown = state.players.isEmpty && state.deletedPlayers.isEmpty ? state : viewModel.matching(query: searchText)
        List {
            activePlayers(shown.players)
            if !shown.deletedPlayers.isEmpty {
                Section {
                    DisclosureGroup("Deleted Players (\(shown.deletedPlayers.count))", isExpanded: $showsDeleted) {
                        ForEach(shown.deletedPlayers, id: \.id) { player in
                            HStack {
                                PlayerColorDot(color: player.color)
                                nameAndCount(player)
                                Spacer()
                                Button("Restore") { viewModel.restore(playerId: player.id) }
                                    .buttonStyle(.borderless)
                                    .accessibilityIdentifier("restore-\(player.name)")
                            }
                        }
                    }
                } footer: {
                    Text("Deleted players keep their past matches but aren't offered when picking players.")
                }
            }
        }
        .overlay {
            if state.players.isEmpty && state.deletedPlayers.isEmpty {
                ContentUnavailableView(
                    "No Players",
                    systemImage: "person.2",
                    description: Text("Add players with the + button, or by starting a match.")
                )
            } else if shown.players.isEmpty && shown.deletedPlayers.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .navigationTitle("Players")
        .searchable(text: $searchText, prompt: "Search players")
        .toolbar {
            ToolbarItem {
                EditButton()
                    .disabled(shown.players.isEmpty && !editMode.isEditing)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Add Player", systemImage: "plus") {
                    addedName = ""
                    isAdding = true
                }
            }
        }
        .environment(\.editMode, $editMode)
        .alert("Add Player", isPresented: $isAdding) {
            TextField("Name", text: $addedName)
                .textInputAutocapitalization(.words)
            Button("Add") {
                if let conflict = viewModel.nameConflict(name: addedName) {
                    // A sheet requested while the alert is still animating away never appears.
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(400))
                        self.conflict = conflict
                    }
                } else if !viewModel.add(name: addedName) {
                    nameFailure = "Couldn't Add Player"
                }
            }
            .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        }
        .nameConflictSheet($conflict, resolver: viewModel)
        .alert("Rename Player", isPresented: isRenaming) {
            TextField("Name", text: $newName)
            Button("Save") {
                if let renaming {
                    if !viewModel.rename(playerId: renaming.id, name: newName) { nameFailure = "Couldn't Rename" }
                }
            }
            .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        }
        .alert(nameFailure ?? "", isPresented: isShowingNameFailure) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Names can't be blank or match another player, including deleted players.")
        }
        .alert("Delete Player?", isPresented: isConfirmingDeletion, presenting: playerToDelete) { player in
            Button("Delete", role: .destructive) { deleteFailed = !viewModel.delete(playerId: player.id) }
            Button("Cancel", role: .cancel) {}
        } message: { player in
            Text("Delete \(player.name)? Their past matches will be kept, and you can restore them from Deleted Players.")
        }
        .alert("Couldn't Delete Player", isPresented: $deleteFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This player is no longer available.")
        }
        .sensoryFeedback(.error, trigger: nameFailure) { _, failure in failure != nil }
        .task {
            for await newState in viewModel.state {
                state = newState
            }
        }
    }

    private var isShowingNameFailure: Binding<Bool> {
        Binding(get: { nameFailure != nil }, set: { if !$0 { nameFailure = nil } })
    }

    private func activePlayers(_ players: [PlayerSummary]) -> some View {
        Section {
            ForEach(players, id: \.id) { player in
                row(player)
                    .swipeActions(allowsFullSwipe: false) {
                        Button("Delete", systemImage: "trash") { playerToDelete = player }
                            .tint(.red)
                    }
                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                        if player.hasCustomColor {
                            Button("Default Color", systemImage: "arrow.counterclockwise") {
                                viewModel.resetColor(playerId: player.id)
                            }
                        }
                    }
            }
            .onDelete { offsets in
                if let index = offsets.first { playerToDelete = players[index] }
            }
        }
    }

    private func row(_ player: PlayerSummary) -> some View {
        HStack {
            Button {
                newName = player.name
                renaming = player
            } label: {
                nameAndCount(player)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.borderless)
            .tint(.primary)
            .accessibilityIdentifier("rename-\(player.name)")
            if editMode.isEditing {
                if player.hasCustomColor {
                    Button("Default Color") { viewModel.resetColor(playerId: player.id) }
                        .buttonStyle(.borderless)
                }
            } else {
                ColorPicker("Color for \(player.name)", selection: colorBinding(for: player), supportsOpacity: false)
                    .labelsHidden()
                    .accessibilityIdentifier("color-\(player.name)")
            }
        }
        .frame(minHeight: 60) // Give the native swipe action room to render as a circle.
    }

    private func nameAndCount(_ player: PlayerSummary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(player.name)
            Text(matchesPlayed(player.matchCount))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var isRenaming: Binding<Bool> {
        Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })
    }

    private var isConfirmingDeletion: Binding<Bool> {
        Binding(get: { playerToDelete != nil }, set: { if !$0 { playerToDelete = nil } })
    }

    private func colorBinding(for player: PlayerSummary) -> Binding<Color> {
        Binding(
            get: { player.color.swiftUIColor },
            set: { color in
                guard let picked = PlayerColor(color) else { return }
                viewModel.setColor(playerId: player.id, color: picked)
            }
        )
    }
}
