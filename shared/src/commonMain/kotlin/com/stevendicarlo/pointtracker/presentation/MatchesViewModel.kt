package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.Match
import com.stevendicarlo.pointtracker.domain.TrackerData
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private const val MAX_LISTED_PLAYERS = 4

data class MatchesState(val gameName: String, val matches: List<MatchSummary>)

/**
 * [listedPlayers] holds at most [MAX_LISTED_PLAYERS] players in column order; with more, it holds one fewer and
 * [morePlayerCount] counts the rest (shown as "+N more"). [leaders], in column order, is empty when nobody leads (no
 * scores yet, or everyone tied).
 */
data class MatchSummary(
    val id: Long,
    val createdAtEpochMillis: Long,
    val listedPlayers: List<MatchPlayer>,
    val morePlayerCount: Int,
    val roundCount: Int,
    val leaders: List<MatchPlayer>,
)

/** Match history for one game, newest first. */
class MatchesViewModel(private val repository: TrackerRepository, private val gameId: Long) {

    val state: Flow<MatchesState?> = repository.data.map(::toState)

    val currentState: MatchesState?
        get() = toState(repository.data.value)

    fun deleteMatch(matchId: Long): Boolean = repository.deleteMatch(gameId, matchId)

    private fun toState(data: TrackerData): MatchesState? {
        val game = data.game(gameId) ?: return null
        val matches = data.matches
            .filter { it.gameId == gameId }
            .sortedWith(compareByDescending<Match> { it.createdAtEpochMillis }.thenByDescending { it.id })
            .map { match ->
                val players = match.playerIds.map { data.player(it).toMatchPlayer(it) }
                val listed = if (players.size <= MAX_LISTED_PLAYERS) players else players.take(MAX_LISTED_PLAYERS - 1)
                MatchSummary(
                    id = match.id,
                    createdAtEpochMillis = match.createdAtEpochMillis,
                    listedPlayers = listed,
                    morePlayerCount = players.size - listed.size,
                    roundCount = match.playedRoundCount,
                    leaders = match.leaderColumns.sorted().map { players[it] },
                )
            }
        return MatchesState(game.name, matches)
    }
}
