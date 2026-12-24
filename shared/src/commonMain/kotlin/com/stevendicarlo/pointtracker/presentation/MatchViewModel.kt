package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.Match
import com.stevendicarlo.pointtracker.domain.Player
import com.stevendicarlo.pointtracker.domain.PlayerChoice
import com.stevendicarlo.pointtracker.domain.TrackerData
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

/**
 * Score grid: one column per player, one row per round, totals at the bottom. [standings] orders players from highest
 * to lowest total for the scoreboard display. [addablePlayers] lists previous players who are not in this match and
 * not deleted, those who have played the most matches first, then alphabetically. [canRemovePlayers] is false when
 * only one player is left, since a match needs someone. [enteredScoresKey] changes exactly when an entered score
 * changes or moves to another round (deleting an empty round renumbers later ones); moving columns or adding empty
 * rounds or players leaves it as is.
 */
data class MatchState(
    val title: String,
    val players: List<MatchPlayer>,
    val rounds: List<RoundRow>,
    val totals: List<TotalCell>,
    val standings: List<Standing>,
    val addablePlayers: List<MatchPlayer>,
    val canRemovePlayers: Boolean,
    val enteredScoresKey: String,
) {
    fun addablePlayersMatching(query: String): List<MatchPlayer> =
        addablePlayers.matchingNames(query, MatchPlayer::name)

    fun addablePlayerSuggestions(query: String): List<MatchPlayer> =
        addablePlayers.suggestedNames(query, MatchPlayer::name)
}

data class MatchPlayer(val id: Long, val name: String, val color: PlayerColor)

/**
 * One player on the scoreboard. [latestRound] is the number of the latest counted round the player has a score in
 * (0 counts; blank doesn't), or 0 when they have none. [isLeader] is false for everyone when all are tied.
 */
data class Standing(val player: MatchPlayer, val points: Int, val latestRound: Int, val isLeader: Boolean)

/**
 * [cells] holds the display text for each column; blank when no score is entered. [isDeletable] is true only for a
 * round with no entries.
 */
data class RoundRow(val number: Int, val cells: List<String>, val isDeletable: Boolean)

data class TotalCell(val points: Int, val isLeader: Boolean)

data class CellPosition(val round: Int, val column: Int)

class MatchViewModel(private val repository: TrackerRepository, private val matchId: Long) : NameConflictResolver {

    val state: Flow<MatchState?> = repository.data.map(::toState)

    val currentState: MatchState?
        get() = toState(repository.data.value)

    /** Whether [text] can appear in a score cell while typing, e.g. "", "-", "-12". */
    fun isAcceptableInput(text: String): Boolean = PARTIAL_SCORE.matches(text)

    /**
     * Records the score typed into a cell; blank text clears it. Returns false for invalid text or a deleted match.
     */
    fun setScore(round: Int, column: Int, text: String): Boolean {
        val points = if (text.isEmpty()) null else parseScore(text) ?: return false
        return repository.updateMatch(matchId) { it.withScore(round, column, points) }
    }

    fun addRound() {
        repository.updateMatch(matchId) { it.withNewRound() }
    }

    /** Starts a separate match for this game with the same players in their current order. */
    fun startRematch(): Long? {
        val match = currentMatch() ?: return null
        return repository.startMatch(match.gameId, match.playerIds.map { PlayerChoice.Existing(it) })?.id
    }

    /** Removes an empty round. Returns false and changes nothing when it has a score. */
    fun deleteRound(round: Int): Boolean {
        if (currentMatch()?.canRemoveRound(round) != true) return false
        return repository.updateMatch(matchId) { it.withRoundRemoved(round) }
    }

    /** Moves the player in column [from] to column [to], taking their scores along. */
    fun movePlayer(from: Int, to: Int) {
        repository.updateMatch(matchId) { it.withPlayerMoved(from, to) }
    }

    /** Adds a previous player as a new last column. Returns false when they are unknown or already playing. */
    fun addExistingPlayer(playerId: Long): Boolean =
        repository.addPlayerToMatch(matchId, PlayerChoice.Existing(playerId)) != null

    /**
     * Adds a new player by name as a new last column. Returns false when the name is blank or a saved player has it
     * (see [nameConflict]).
     */
    fun addPlayer(name: String): Boolean {
        if (repository.data.value.newNameProblem(name) != null) return false
        return repository.addPlayerToMatch(matchId, PlayerChoice.New(name)) != null
    }

    override fun nameConflict(name: String): NameConflict? =
        repository.data.value.nameConflict(name, playing(), canAddActive = true)

    override fun problemWithNewName(name: String): NameProblem? = repository.data.value.newNameProblem(name)

    /** Adds the existing player as a new last column, restoring them if they were deleted. */
    override fun useExistingPlayer(conflict: NameConflict): Boolean {
        if (conflict.option !in setOf(ExistingPlayerOption.ADD, ExistingPlayerOption.RESTORE)) return false
        if (!repository.data.value.isCurrent(conflict, playing(), canAddActive = true)) return false
        return addExistingPlayer(conflict.existing.id)
    }

    override fun addUnderNewName(conflict: NameConflict, newName: String): Boolean = addPlayer(newName)

    override fun renameExistingPlayer(conflict: NameConflict, newName: String): Boolean {
        if (!repository.data.value.isCurrent(conflict, playing(), canAddActive = true)) return false
        if (problemWithNewName(newName) != null || !repository.renamePlayer(conflict.existing.id, newName)) return false
        return addPlayer(conflict.typedName)
    }

    private fun playing(): List<Long> = currentMatch()?.playerIds.orEmpty()

    /**
     * Removes a player's column and all their scores from this match. Their profile and other matches are kept.
     * Returns false when they aren't playing or are the only player left.
     */
    fun removePlayer(playerId: Long): Boolean {
        if (currentMatch()?.canRemovePlayer(playerId) != true) return false
        return repository.updateMatch(matchId) { it.withPlayerRemoved(playerId) }
    }

    /** The saved score for a cell as display text: blank when unscored, otherwise normalized (e.g. "007" is "7"). */
    fun cellText(round: Int, column: Int): String =
        currentMatch()?.rounds?.getOrNull(round)?.getOrNull(column)?.toString().orEmpty()

    /**
     * Returns the cell after ([round], [column]) in entry order: left to right, then the next round. Leaving the last
     * cell adds a new round so entry can continue uninterrupted.
     */
    fun advance(round: Int, column: Int): CellPosition? {
        val match = currentMatch() ?: return null
        if (column + 1 < match.playerIds.size) return CellPosition(round, column + 1)
        if (round + 1 >= match.rounds.size) addRound()
        return CellPosition(round + 1, 0)
    }

    /** The scoreboard counting only the first [roundCount] rounds: totals, rounds played, order, and leader. */
    fun standingsThrough(roundCount: Int): List<Standing> {
        val data = repository.data.value
        val match = data.match(matchId) ?: return emptyList()
        return standings(data, match, roundCount)
    }

    private fun currentMatch() = repository.data.value.match(matchId)

    private fun toState(data: TrackerData): MatchState? {
        val match = data.match(matchId) ?: return null
        val leaders = match.leaderColumns
        val totals = match.totals
        val players = match.playerIds.map { id -> data.player(id).toMatchPlayer(id) }
        return MatchState(
            title = data.game(match.gameId)?.name.orEmpty(),
            players = players,
            rounds = match.rounds.mapIndexed { index, scores ->
                RoundRow(
                    number = index + 1,
                    cells = scores.map { it?.toString().orEmpty() },
                    isDeletable = match.canRemoveRound(index),
                )
            },
            totals = totals.mapIndexed { column, points -> TotalCell(points, column in leaders) },
            standings = standings(data, match, match.rounds.size),
            addablePlayers = data.playersByMatchesPlayed()
                .filter { it.id !in match.playerIds && !it.isDeleted }
                .map { it.toMatchPlayer(it.id) },
            canRemovePlayers = match.playerIds.size > 1,
            enteredScoresKey = match.rounds.flatMapIndexed { round, scores ->
                scores.mapIndexedNotNull { column, score -> score?.let { "$round:${match.playerIds[column]}=$it" } }
            }.sorted().joinToString(","),
        )
    }

    private fun standings(data: TrackerData, match: Match, roundCount: Int): List<Standing> {
        val totals = match.totalsThrough(roundCount)
        val latest = match.latestRoundPlayedThrough(roundCount)
        val leaders = match.leaderColumnsThrough(roundCount)
        return match.standingsThrough(roundCount).map { column ->
            val id = match.playerIds[column]
            Standing(data.player(id).toMatchPlayer(id), totals[column], latest[column], column in leaders)
        }
    }

    private companion object {
        const val MAX_DIGITS = 6
        val PARTIAL_SCORE = Regex("-?\\d{0,$MAX_DIGITS}")

        fun parseScore(text: String): Int? = text.takeIf { PARTIAL_SCORE.matches(it) }?.toIntOrNull()
    }
}

internal fun Player?.toMatchPlayer(id: Long) =
    MatchPlayer(id, this?.name.orEmpty(), this?.displayColor ?: PlayerColor.forIndex(0))
