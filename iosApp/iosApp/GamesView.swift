import Shared
import SwiftUI

struct GamesView: View {
    private let viewModel: GamesViewModel
    private let onAdded: (Int64) -> Void
    @State private var state: GamesState
    @State private var isAddingGame = false
    @State private var newGameName = ""
    @State private var addGameFailed = false

    init(repository: TrackerRepository, onAdded: @escaping (Int64) -> Void) {
        let viewModel = GamesViewModel(repository: repository)
        self.viewModel = viewModel
        self.onAdded = onAdded
        _state = State(initialValue: viewModel.currentState)
    }

    var body: some View {
        List(state.games, id: \.id) { game in
            NavigationLink(value: Route.game(game.id)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.name)
                    Text("^[\(Int(game.matchCount)) match](inflect: true)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .overlay {
            if state.games.isEmpty {
                ContentUnavailableView(
                    "No Games",
                    systemImage: "dice",
                    description: Text("Add a game to start keeping score.")
                )
            }
        }
        .navigationTitle("Games")
        .toolbar {
            Button("Add Game", systemImage: "plus") {
                newGameName = ""
                isAddingGame = true
            }
        }
        .alert("New Game", isPresented: $isAddingGame) {
            TextField("Name", text: $newGameName)
            Button("Add") {
                if let gameId = viewModel.addGame(name: newGameName) {
                    onAdded(gameId.int64Value)
                } else {
                    addGameFailed = true
                }
            }
            .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        }
        .alert("Couldn't Add Game", isPresented: $addGameFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Game names can't be blank or match an existing game.")
        }
        .task {
            for await newState in viewModel.state {
                state = newState
            }
        }
    }
}
