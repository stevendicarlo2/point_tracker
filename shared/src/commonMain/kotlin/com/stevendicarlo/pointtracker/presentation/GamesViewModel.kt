package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.TrackerData
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

data class GamesState(val games: List<GameSummary>)

data class GameSummary(val id: Long, val name: String, val matchCount: Int)

/** Home screen: the list of games. */
class GamesViewModel(private val repository: TrackerRepository) {

    val state: Flow<GamesState> = repository.data.map(::toState)

    val currentState: GamesState
        get() = toState(repository.data.value)

    /** Returns the new game's ID, or null when the name is blank or already used. */
    fun addGame(name: String): Long? = repository.addGame(name)?.id

    fun deleteGame(gameId: Long): Boolean = repository.deleteGame(gameId)

    private fun toState(data: TrackerData) = GamesState(
        games = data.games
            .sortedBy { it.name.lowercase() }
            .map { game -> GameSummary(game.id, game.name, data.matches.count { it.gameId == game.id }) },
    )
}
