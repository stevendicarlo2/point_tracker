package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.Match
import com.stevendicarlo.pointtracker.domain.TrackerData
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

data class MatchesState(val gameName: String, val matches: List<MatchSummary>)

/** [leaderNames] is empty when nobody leads (no scores yet, or everyone tied). */
data class MatchSummary(
    val id: Long,
    val createdAtEpochMillis: Long,
    val playerNames: String,
    val roundCount: Int,
    val leaderNames: String,
)

/** Match history for one game, newest first. */
class MatchesViewModel(private val repository: TrackerRepository, private val gameId: Long) {

    val state: Flow<MatchesState> = repository.data.map(::toState)

    val currentState: MatchesState
        get() = toState(repository.data.value)

    private fun toState(data: TrackerData): MatchesState {
        val game = checkNotNull(data.game(gameId)) { "No game $gameId" }
        val matches = data.matches
            .filter { it.gameId == gameId }
            .sortedWith(compareByDescending<Match> { it.createdAtEpochMillis }.thenByDescending { it.id })
            .map { match ->
                val names = match.playerIds.map { data.player(it)?.name.orEmpty() }
                MatchSummary(
                    id = match.id,
                    createdAtEpochMillis = match.createdAtEpochMillis,
                    playerNames = names.joinToString(", "),
                    roundCount = match.playedRoundCount,
                    leaderNames = match.leaderColumns.sorted().joinToString(", ") { names[it] },
                )
            }
        return MatchesState(game.name, matches)
    }
}
