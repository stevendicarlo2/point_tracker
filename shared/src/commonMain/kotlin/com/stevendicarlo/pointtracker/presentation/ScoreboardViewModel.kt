package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.domain.Game
import com.stevendicarlo.pointtracker.domain.Player
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update

data class ScoreboardState(
    val players: List<Player> = emptyList(),
    val leaderIds: Set<Int> = emptySet(),
)

/** Platform-agnostic scoreboard screen logic. Native UIs observe [state] and call the action methods. */
class ScoreboardViewModel(initialGame: Game = Game()) {

    private var game = initialGame
    private val _state = MutableStateFlow(game.toState())
    val state: StateFlow<ScoreboardState> = _state.asStateFlow()

    /** Returns false and leaves the game unchanged when [name] is blank. */
    fun addPlayer(name: String): Boolean {
        if (name.isBlank()) return false
        apply { it.addPlayer(name) }
        return true
    }

    fun removePlayer(playerId: Int) = apply { it.removePlayer(playerId) }

    fun adjustScore(playerId: Int, delta: Int) = apply { it.adjustScore(playerId, delta) }

    fun resetScores() = apply { it.resetScores() }

    private fun apply(transform: (Game) -> Game) {
        game = transform(game)
        _state.update { game.toState() }
    }

    private fun Game.toState() = ScoreboardState(players = players, leaderIds = leaderIds)
}
