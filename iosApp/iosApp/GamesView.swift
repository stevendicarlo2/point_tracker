import Shared
import SwiftUI

struct GamesView: View {
    private let viewModel: GamesViewModel
    private let onAdded: (Int64) -> Void
    @State private var state: GamesState
    @State private var isAddingGame = false
    @State private var newGameName = ""
    @State private var addGameFailed = false
    @State private var gameToDelete: GameSummary?
    @State private var deleteFailed = false
    @State private var editMode: EditMode = .inactive

    init(repository: TrackerRepository, onAdded: @escaping (Int64) -> Void) {
        let viewModel = GamesViewModel(repository: repository)
        self.viewModel = viewModel
        self.onAdded = onAdded
        _state = State(initialValue: viewModel.currentState)
    }

    var body: some View {
        let games = state.games
        List {
            ForEach(games, id: \.id) { game in
                NavigationLink(value: Route.game(game.id)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(game.name)
                        Text("^[\(Int(game.matchCount)) match](inflect: true)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 60) // Give the native swipe action room to render as a circle.
                }
                .accessibilityIdentifier("game-\(game.id)")
                .swipeActions(allowsFullSwipe: false) {
                    // This opens confirmation; a destructive swipe role would remove the row immediately.
                    Button("Delete", systemImage: "trash") { gameToDelete = game }
                        .tint(.red)
                }
            }
            .onDelete { offsets in
                if let index = offsets.first { gameToDelete = games[index] }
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
            EditButton()
                .disabled(games.isEmpty && !editMode.isEditing)
            Button("Add Game", systemImage: "plus") {
                newGameName = ""
                isAddingGame = true
            }
        }
        .environment(\.editMode, $editMode)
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
        .alert("Delete Game?", isPresented: isConfirmingDeletion, presenting: gameToDelete) { game in
            Button("Delete", role: .destructive) { deleteFailed = !viewModel.deleteGame(gameId: game.id) }
            Button("Cancel", role: .cancel) {}
        } message: { game in
            Text("Delete \(game.name) and all of its saved matches? Player profiles will be kept.")
        }
        .alert("Couldn't Delete Game", isPresented: $deleteFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This game is no longer available.")
        }
        .task {
            for await newState in viewModel.state {
                state = newState
            }
        }
    }

    private var isConfirmingDeletion: Binding<Bool> {
        Binding(get: { gameToDelete != nil }, set: { if !$0 { gameToDelete = nil } })
    }
}
