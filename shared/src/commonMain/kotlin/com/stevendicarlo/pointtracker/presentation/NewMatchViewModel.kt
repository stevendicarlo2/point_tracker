package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.PlayerChoice
import com.stevendicarlo.pointtracker.domain.TrackerData
import com.stevendicarlo.pointtracker.domain.normalizeName
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.update

/** [selectedPlayers] is in column order. [previousPlayers] lists everyone who has played before. */
data class NewMatchState(
    val selectedPlayers: List<SelectedPlayer>,
    val previousPlayers: List<PlayerOption>,
    val canStart: Boolean,
)

data class SelectedPlayer(val key: String, val name: String)

data class PlayerOption(val id: Long, val name: String, val isSelected: Boolean)

/**
 * Sets up a new match. Selection is local until [start]; new players are only saved once the match starts,
 * so a cancelled setup leaves no trace.
 */
class NewMatchViewModel(private val repository: TrackerRepository, private val gameId: Long) {

    private val choices = MutableStateFlow<List<PlayerChoice>>(emptyList())

    val state: Flow<NewMatchState> = combine(repository.data, choices, ::toState)

    val currentState: NewMatchState
        get() = toState(repository.data.value, choices.value)

    fun togglePlayer(playerId: Long) {
        val choice = PlayerChoice.Existing(playerId)
        choices.update { if (choice in it) it - choice else it + choice }
    }

    fun removePlayer(key: String) {
        choices.update { current -> current.filterNot { it.key == key } }
    }

    /** Adds a player by name, reusing a previous player with the same name. Returns false when the name is blank. */
    fun addPlayer(name: String): Boolean {
        val normalized = normalizeName(name) ?: return false
        val choice = repository.data.value.playerNamed(normalized)?.let { PlayerChoice.Existing(it.id) }
            ?: PlayerChoice.New(normalized)
        choices.update { current -> if (current.any { it.key == choice.key }) current else current + choice }
        return true
    }

    /** Saves the match and any new players. Returns the match id, or null when no players are selected. */
    fun start(): Long? = repository.startMatch(gameId, choices.value)?.id

    private fun toState(data: TrackerData, choices: List<PlayerChoice>): NewMatchState {
        val selected = choices.mapNotNull { choice ->
            val name = when (choice) {
                is PlayerChoice.Existing -> data.player(choice.playerId)?.name ?: return@mapNotNull null
                is PlayerChoice.New -> choice.name
            }
            SelectedPlayer(choice.key, name)
        }
        val selectedIds = choices.filterIsInstance<PlayerChoice.Existing>().mapTo(mutableSetOf()) { it.playerId }
        val previous = data.players
            .sortedBy { it.name.lowercase() }
            .map { PlayerOption(it.id, it.name, it.id in selectedIds) }
        return NewMatchState(selected, previous, canStart = selected.isNotEmpty())
    }
}

private val PlayerChoice.key: String
    get() = when (this) {
        is PlayerChoice.Existing -> "player-$playerId"
        is PlayerChoice.New -> "new-${name.lowercase()}"
    }
