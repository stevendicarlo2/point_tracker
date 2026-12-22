import Shared
import SwiftUI

/// Every player, most matches first, with a color picker so each can choose any color.
struct PlayersView: View {
    private let viewModel: PlayersViewModel
    @State private var state: PlayersState

    init(repository: TrackerRepository) {
        let viewModel = PlayersViewModel(repository: repository)
        self.viewModel = viewModel
        _state = State(initialValue: viewModel.currentState)
    }

    var body: some View {
        List(state.players, id: \.id) { player in
            ColorPicker(selection: colorBinding(for: player), supportsOpacity: false) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.name)
                    Text("^[\(Int(player.matchCount)) match](inflect: true)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityIdentifier("color-\(player.name)")
            .swipeActions {
                if player.hasCustomColor {
                    Button("Default Color") { viewModel.resetColor(playerId: player.id) }
                }
            }
        }
        .overlay {
            if state.players.isEmpty {
                ContentUnavailableView(
                    "No Players",
                    systemImage: "person.2",
                    description: Text("Players appear here once they've played a match.")
                )
            }
        }
        .navigationTitle("Players")
        .task {
            for await newState in viewModel.state {
                state = newState
            }
        }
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
