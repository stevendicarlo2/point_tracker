import Shared
import SwiftUI

/// Every player, most matches first. Tap a name to rename, tap the swatch to pick any color, swipe to delete.
/// Deleted players keep their history and are listed, collapsed, at the bottom where they can be restored.
struct PlayersView: View {
    private let viewModel: PlayersViewModel
    @State private var state: PlayersState
    @State private var renaming: PlayerSummary?
    @State private var newName = ""
    @State private var renameFailed = false
    @State private var showsDeleted = false

    init(repository: TrackerRepository) {
        let viewModel = PlayersViewModel(repository: repository)
        self.viewModel = viewModel
        _state = State(initialValue: viewModel.currentState)
    }

    var body: some View {
        List {
            Section {
                ForEach(state.players, id: \.id) { player in
                    row(player)
                        .swipeActions {
                            Button("Delete", role: .destructive) { viewModel.delete(playerId: player.id) }
                            if player.hasCustomColor {
                                Button("Default Color") { viewModel.resetColor(playerId: player.id) }
                            }
                        }
                }
            }
            if !state.deletedPlayers.isEmpty {
                Section {
                    DisclosureGroup("Deleted Players (\(state.deletedPlayers.count))", isExpanded: $showsDeleted) {
                        ForEach(state.deletedPlayers, id: \.id) { player in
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
                    description: Text("Players appear here once they've played a match.")
                )
            }
        }
        .navigationTitle("Players")
        .alert("Rename Player", isPresented: isRenaming) {
            TextField("Name", text: $newName)
            Button("Save") {
                if let renaming {
                    renameFailed = !viewModel.rename(playerId: renaming.id, name: newName)
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Couldn't Rename", isPresented: $renameFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Names can't be blank or match another player, including deleted players.")
        }
        .sensoryFeedback(.error, trigger: renameFailed) { _, failed in failed }
        .task {
            for await newState in viewModel.state {
                state = newState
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
            ColorPicker("Color for \(player.name)", selection: colorBinding(for: player), supportsOpacity: false)
                .labelsHidden()
                .accessibilityIdentifier("color-\(player.name)")
        }
    }

    private func nameAndCount(_ player: PlayerSummary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(player.name)
            Text("^[\(Int(player.matchCount)) match](inflect: true)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var isRenaming: Binding<Bool> {
        Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })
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
