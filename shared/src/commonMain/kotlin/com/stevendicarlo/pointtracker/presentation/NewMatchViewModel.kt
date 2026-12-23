package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.PlayerChoice
import com.stevendicarlo.pointtracker.domain.TrackerData
import com.stevendicarlo.pointtracker.domain.leastUsedColorAmong
import com.stevendicarlo.pointtracker.domain.moved
import com.stevendicarlo.pointtracker.domain.normalizeName
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.update

/**
 * [selectedPlayers] is in column order. [options] lists everyone who can be picked: previous players who aren't deleted
 * plus names typed during this setup, those who have played the most matches first, then alphabetically. Typing a
 * deleted player's name picks that player (starting the match restores them) and lists them like a typed name. Typed
 * names stay listed after being unchecked so they can be checked again.
 */
data class NewMatchState(
    val selectedPlayers: List<SelectedPlayer>,
    val options: List<PlayerOption>,
    val canStart: Boolean,
)

/** A typed name gets its color as soon as it's added, the one it will be saved with. */
data class SelectedPlayer(val key: String, val name: String, val color: PlayerColor)

data class PlayerOption(val key: String, val name: String, val color: PlayerColor, val isSelected: Boolean)

/** A name typed during setup, with the color it will be saved with: [colorIndex], or [customColor] once picked. */
private data class TypedName(val name: String, val colorIndex: Int, val customColor: Int? = null)

/**
 * Sets up a new match. Selection is local until [start]; new players are only saved once the match starts,
 * so a cancelled setup leaves no trace.
 */
class NewMatchViewModel(private val repository: TrackerRepository, private val gameId: Long) {

    private val selectedKeys = MutableStateFlow<List<String>>(emptyList())
    private val typedNames = MutableStateFlow<List<TypedName>>(emptyList())

    val state: Flow<NewMatchState> = combine(repository.data, selectedKeys, typedNames, ::toState)

    val currentState: NewMatchState
        get() = toState(repository.data.value, selectedKeys.value, typedNames.value)

    /** Selects or unselects the option with [key]; a newly selected player becomes the last column. */
    fun togglePlayer(key: String) {
        if (optionChoices(repository.data.value, typedNames.value).none { it.key == key }) return
        selectedKeys.update { current -> if (key in current) current - key else current + key }
    }

    /** Moves the selected player at [from] so they end up at index [to], changing their column. */
    fun movePlayer(from: Int, to: Int) {
        selectedKeys.update { current ->
            require(from in current.indices && to in current.indices) { "Cannot move $from to $to" }
            current.moved(from, to)
        }
    }

    /**
     * Adds a player by name, reusing a previous player with the same name. A new name gets the color used least among
     * saved players and the names already typed. Returns false when the name is blank.
     */
    fun addPlayer(name: String): Boolean {
        val normalized = normalizeName(name) ?: return false
        val data = repository.data.value
        val existing = data.playerNamed(normalized)
        if (existing == null || existing.isDeleted) {
            typedNames.update { names ->
                if (names.any { it.name.equals(normalized, ignoreCase = true) }) {
                    names
                } else {
                    val used = data.players.map { it.colorIndex } + names.map { it.colorIndex }
                    names + TypedName(normalized, leastUsedColorAmong(used))
                }
            }
        }
        val key = existing?.let { PlayerChoice.Existing(it.id).key } ?: PlayerChoice.New(normalized).key
        selectedKeys.update { current -> if (key in current) current else current + key }
        return true
    }

    /**
     * Sets a player's own color. A saved player's color changes right away, as on the Players tab; a new player is
     * saved with it when the match starts.
     */
    fun setPlayerColor(key: String, color: PlayerColor) {
        when (val choice = optionChoices(repository.data.value, typedNames.value).find { it.key == key }) {
            is PlayerChoice.Existing -> repository.setPlayerColor(choice.playerId, color.rgb)
            is PlayerChoice.New -> typedNames.update { names ->
                names.map { typed -> if (PlayerChoice.New(typed.name).key == key) typed.copy(customColor = color.rgb) else typed }
            }
            null -> Unit
        }
    }

    /**
     * Players to suggest while typing [query]: options whose name contains it, ignoring case, that aren't selected
     * yet, in the same order as [NewMatchState.options]. Empty for a blank query.
     */
    fun suggestions(query: String): List<PlayerOption> {
        val text = query.trim().takeIf { it.isNotEmpty() } ?: return emptyList()
        return currentState.options
            .filter { !it.isSelected && nameMatches(it.name, text) }
            .take(MAX_SUGGESTIONS)
    }

    /** [NewMatchState.options] whose names contain [query], ignoring case; all of them for a blank query. */
    fun optionsMatching(query: String): List<PlayerOption> = currentState.options.filter { nameMatches(it.name, query) }

    /** Saves the match and any new players. Returns the match id, or null when no players are selected. */
    fun start(): Long? {
        val choices = optionChoices(repository.data.value, typedNames.value).associateBy { it.key }
        return repository.startMatch(gameId, selectedKeys.value.mapNotNull { choices[it] })?.id
    }

    private fun optionChoices(data: TrackerData, typedNames: List<TypedName>): List<PlayerChoice> {
        val activePlayers: List<PlayerChoice> = data.players.filterNot { it.isDeleted }.map { PlayerChoice.Existing(it.id) }
        // A typed name is a new player, or a deleted player brought back by typing their name.
        val typed = typedNames.map { typed ->
            data.playerNamed(typed.name)?.let { PlayerChoice.Existing(it.id) }
                ?: PlayerChoice.New(typed.name, typed.colorIndex, typed.customColor)
        }
        return (activePlayers + typed).distinctBy { it.key }
    }

    private fun toState(data: TrackerData, selectedKeys: List<String>, typedNames: List<TypedName>): NewMatchState {
        val choices = optionChoices(data, typedNames).associateBy { it.key }
        val selected = selectedKeys.mapNotNull { key ->
            val choice = choices[key] ?: return@mapNotNull null
            val (name, color) = data.describe(choice) ?: return@mapNotNull null
            SelectedPlayer(key, name, color)
        }
        val counts = data.matchCounts()
        val options = choices.values
            .mapNotNull { choice ->
                val (name, color) = data.describe(choice) ?: return@mapNotNull null
                val matchCount = (choice as? PlayerChoice.Existing)?.let { counts[it.playerId] } ?: 0
                matchCount to PlayerOption(choice.key, name, color, choice.key in selectedKeys)
            }
            .sortedWith(compareByDescending<Pair<Int, PlayerOption>> { it.first }.thenBy { it.second.name.lowercase() })
            .map { it.second }
        return NewMatchState(selected, options, canStart = selected.isNotEmpty())
    }

    /** Display name and color for a choice. Null for an unknown player. */
    private fun TrackerData.describe(choice: PlayerChoice): Pair<String, PlayerColor>? = when (choice) {
        is PlayerChoice.Existing -> player(choice.playerId)?.let { it.name to it.displayColor }
        is PlayerChoice.New -> choice.name to (choice.customColor?.let(PlayerColor::fromRgb) ?: PlayerColor.forIndex(choice.colorIndex ?: 0))
    }

    private companion object {
        const val MAX_SUGGESTIONS = 5
    }
}

private val PlayerChoice.key: String
    get() = when (this) {
        is PlayerChoice.Existing -> "player-$playerId"
        is PlayerChoice.New -> "new-${name.lowercase()}"
    }
