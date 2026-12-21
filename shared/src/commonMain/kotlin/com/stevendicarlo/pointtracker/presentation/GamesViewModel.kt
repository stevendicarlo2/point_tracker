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

    /** Returns false when the name is blank or another game already uses it. */
    fun addGame(name: String): Boolean = repository.addGame(name) != null

    private fun toState(data: TrackerData) = GamesState(
        games = data.games
            .sortedBy { it.name.lowercase() }
            .map { game -> GameSummary(game.id, game.name, data.matches.count { it.gameId == game.id }) },
    )
}
