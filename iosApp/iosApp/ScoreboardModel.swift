import Observation
import Shared

/// Bridges the shared `ScoreboardViewModel` into SwiftUI observation. Holds no game logic of its own.
@MainActor
@Observable
final class ScoreboardModel {
    private let viewModel: ScoreboardViewModel
    private(set) var state: ScoreboardState

    init(viewModel: ScoreboardViewModel = ScoreboardViewModel(initialGame: Game(players: []))) {
        self.viewModel = viewModel
        self.state = viewModel.state.value
    }

    func observe() async {
        for await newState in viewModel.state {
            state = newState
        }
    }

    func addPlayer(named name: String) -> Bool { viewModel.addPlayer(name: name) }
    func removePlayer(_ player: Player) { viewModel.removePlayer(playerId: player.id) }
    func adjustScore(of player: Player, by delta: Int32) { viewModel.adjustScore(playerId: player.id, delta: delta) }
    func resetScores() { viewModel.resetScores() }
    func isLeader(_ player: Player) -> Bool { state.leaderIds.contains(KotlinInt(int: player.id)) }
}
