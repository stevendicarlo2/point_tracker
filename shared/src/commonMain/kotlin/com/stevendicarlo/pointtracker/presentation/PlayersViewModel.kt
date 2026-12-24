package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.TrackerData
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

/**
 * [players] are everyone who can be picked for a match; [deletedPlayers] are hidden from picking but keep their
 * history. Both list those in the most matches first, then alphabetically.
 */
data class PlayersState(val players: List<PlayerSummary>, val deletedPlayers: List<PlayerSummary>)

/** [hasCustomColor] is true when the player picked [color] themselves rather than keeping their assigned one. */
data class PlayerSummary(
    val id: Long,
    val name: String,
    val color: PlayerColor,
    val hasCustomColor: Boolean,
    val matchCount: Int,
)

/** Players screen: every player, their name, and their color. */
class PlayersViewModel(private val repository: TrackerRepository) : NameConflictResolver {

    val state: Flow<PlayersState> = repository.data.map(::toState)

    val currentState: PlayersState
        get() = toState(repository.data.value)

    /** [currentState] narrowed to players whose names contain [query], ignoring case; everyone for a blank query. */
    fun matching(query: String): PlayersState {
        val state = currentState
        return PlayersState(
            players = state.players.filter { nameMatches(it.name, query) },
            deletedPlayers = state.deletedPlayers.filter { nameMatches(it.name, query) },
        )
    }

    /** Adds a player who hasn't played yet. Returns false for a blank name or one another player already uses. */
    fun add(name: String): Boolean = repository.addPlayer(name) != null

    /** Every saved player is already listed here, so only a deleted one can be used (by restoring them). */
    override fun nameConflict(name: String): NameConflict? =
        repository.data.value.nameConflict(name, playing = emptyList(), canAddActive = false)

    override fun problemWithNewName(name: String): NameProblem? = repository.data.value.newNameProblem(name)

    override fun useExistingPlayer(conflict: NameConflict): Boolean {
        if (conflict.option != ExistingPlayerOption.RESTORE) return false
        if (!repository.data.value.isCurrent(conflict, emptyList(), canAddActive = false)) return false
        return repository.setPlayerDeleted(conflict.existing.id, deleted = false)
    }

    override fun addUnderNewName(conflict: NameConflict, newName: String): Boolean = add(newName)

    override fun renameExistingPlayer(conflict: NameConflict, newName: String): Boolean {
        if (!repository.data.value.isCurrent(conflict, emptyList(), canAddActive = false)) return false
        if (problemWithNewName(newName) != null || !rename(conflict.existing.id, newName)) return false
        return add(conflict.typedName)
    }

    /** Gives a player a color of their choosing, used everywhere they appear. */
    fun setColor(playerId: Long, color: PlayerColor) {
        repository.setPlayerColor(playerId, color.rgb)
    }

    /** Returns a player to their assigned color. */
    fun resetColor(playerId: Long) {
        repository.setPlayerColor(playerId, null)
    }

    /** Renames a player everywhere, including past matches. Returns false for a blank name or one already in use. */
    fun rename(playerId: Long, name: String): Boolean = repository.renamePlayer(playerId, name)

    /** Stops offering a player when picking players. Their past matches are unchanged. */
    fun delete(playerId: Long): Boolean = repository.setPlayerDeleted(playerId, deleted = true)

    fun restore(playerId: Long) {
        repository.setPlayerDeleted(playerId, deleted = false)
    }

    private fun toState(data: TrackerData): PlayersState {
        val counts = data.matchCounts()
        val summaries = data.playersByMatchesPlayed().map { player ->
            player.isDeleted to PlayerSummary(
                player.id, player.name, player.displayColor, player.customColor != null, counts[player.id] ?: 0,
            )
        }
        return PlayersState(
            players = summaries.filterNot { it.first }.map { it.second },
            deletedPlayers = summaries.filter { it.first }.map { it.second },
        )
    }
}
