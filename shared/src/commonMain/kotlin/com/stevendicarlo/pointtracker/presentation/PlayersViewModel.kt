package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.TrackerData
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

/** Everyone who has played, those in the most matches first, then alphabetically. */
data class PlayersState(val players: List<PlayerSummary>)

/** [hasCustomColor] is true when the player picked [color] themselves rather than keeping their assigned one. */
data class PlayerSummary(
    val id: Long,
    val name: String,
    val color: PlayerColor,
    val hasCustomColor: Boolean,
    val matchCount: Int,
)

/** Players screen: every player and their color. */
class PlayersViewModel(private val repository: TrackerRepository) {

    val state: Flow<PlayersState> = repository.data.map(::toState)

    val currentState: PlayersState
        get() = toState(repository.data.value)

    /** Gives a player a color of their choosing, used everywhere they appear. */
    fun setColor(playerId: Long, color: PlayerColor) {
        repository.setPlayerColor(playerId, color.rgb)
    }

    /** Returns a player to their assigned color. */
    fun resetColor(playerId: Long) {
        repository.setPlayerColor(playerId, null)
    }

    private fun toState(data: TrackerData): PlayersState {
        val counts = data.matchCounts()
        return PlayersState(
            players = data.playersByMatchesPlayed().map { player ->
                PlayerSummary(player.id, player.name, player.displayColor, player.customColor != null, counts[player.id] ?: 0)
            },
        )
    }
}
