package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.PlayerChoice
import com.stevendicarlo.pointtracker.domain.TrackerData
import com.stevendicarlo.pointtracker.domain.moved
import com.stevendicarlo.pointtracker.domain.normalizeName
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.update

/**
 * [selectedPlayers] is in column order. [options] lists everyone who can be picked: previous players who aren't deleted
 * plus names typed during this setup, those who have played the most matches first, then alphabetically. Typing a
 * deleted player's name picks that player (starting the match restores them) and lists them like a typed name. Typed names stay listed after being unchecked so they can be checked again.
 */
data class NewMatchState(
    val selectedPlayers: List<SelectedPlayer>,
    val options: List<PlayerOption>,
    val canStart: Boolean,
)

/** [color] is null for a typed name: it gets a color only when the match starts and the player is saved. */
data class SelectedPlayer(val key: String, val name: String, val color: PlayerColor?)

data class PlayerOption(val key: String, val name: String, val color: PlayerColor?, val isSelected: Boolean)

/**
 * Sets up a new match. Selection is local until [start]; new players are only saved once the match starts,
 * so a cancelled setup leaves no trace.
 */
class NewMatchViewModel(private val repository: TrackerRepository, private val gameId: Long) {

    private val choices = MutableStateFlow<List<PlayerChoice>>(emptyList())
    private val typedNames = MutableStateFlow<List<String>>(emptyList())

    val state: Flow<NewMatchState> = combine(repository.data, choices, typedNames, ::toState)

    val currentState: NewMatchState
        get() = toState(repository.data.value, choices.value, typedNames.value)

    /** Selects or unselects the option with [key]; a newly selected player becomes the last column. */
    fun togglePlayer(key: String) {
        val choice = optionChoices(repository.data.value, typedNames.value).find { it.key == key } ?: return
        choices.update { current ->
            if (current.any { it.key == key }) current.filterNot { it.key == key } else current + choice
        }
    }

    /** Moves the selected player at [from] so they end up at index [to], changing their column. */
    fun movePlayer(from: Int, to: Int) {
        choices.update { current ->
            require(from in current.indices && to in current.indices) { "Cannot move $from to $to" }
            current.moved(from, to)
        }
    }

    /** Adds a player by name, reusing a previous player with the same name. Returns false when the name is blank. */
    fun addPlayer(name: String): Boolean {
        val normalized = normalizeName(name) ?: return false
        val existing = repository.data.value.playerNamed(normalized)
        val choice = existing?.let { PlayerChoice.Existing(it.id) } ?: PlayerChoice.New(normalized)
        if (choice is PlayerChoice.New || existing?.isDeleted == true) {
            typedNames.update { names -> if (names.any { PlayerChoice.New(it).key == choice.key }) names else names + normalized }
        }
        choices.update { current -> if (current.any { it.key == choice.key }) current else current + choice }
        return true
    }

    /** Saves the match and any new players. Returns the match id, or null when no players are selected. */
    fun start(): Long? = repository.startMatch(gameId, choices.value)?.id

    private fun optionChoices(data: TrackerData, typedNames: List<String>): List<PlayerChoice> {
        val activePlayers: List<PlayerChoice> = data.players.filterNot { it.isDeleted }.map { PlayerChoice.Existing(it.id) }
        // A typed name is a new player, or a deleted player brought back by typing their name.
        val typed = typedNames.map { name -> data.playerNamed(name)?.let { PlayerChoice.Existing(it.id) } ?: PlayerChoice.New(name) }
        return (activePlayers + typed).distinctBy { it.key }
    }

    private fun toState(data: TrackerData, choices: List<PlayerChoice>, typedNames: List<String>): NewMatchState {
        val selected = choices.mapNotNull { choice ->
            val (name, color) = data.describe(choice) ?: return@mapNotNull null
            SelectedPlayer(choice.key, name, color)
        }
        val selectedKeys = choices.mapTo(mutableSetOf()) { it.key }
        val counts = data.matchCounts()
        val options = optionChoices(data, typedNames)
            .mapNotNull { choice ->
                val (name, color) = data.describe(choice) ?: return@mapNotNull null
                val matchCount = (choice as? PlayerChoice.Existing)?.let { counts[it.playerId] } ?: 0
                matchCount to PlayerOption(choice.key, name, color, choice.key in selectedKeys)
            }
            .sortedWith(compareByDescending<Pair<Int, PlayerOption>> { it.first }.thenBy { it.second.name.lowercase() })
            .map { it.second }
        return NewMatchState(selected, options, canStart = selected.isNotEmpty())
    }

    /** Display name and color for a choice; typed names have no color yet. Null for an unknown player. */
    private fun TrackerData.describe(choice: PlayerChoice): Pair<String, PlayerColor?>? = when (choice) {
        is PlayerChoice.Existing -> player(choice.playerId)?.let { it.name to it.displayColor }
        is PlayerChoice.New -> choice.name to null
    }
}

private val PlayerChoice.key: String
    get() = when (this) {
        is PlayerChoice.Existing -> "player-$playerId"
        is PlayerChoice.New -> "new-${name.lowercase()}"
    }
