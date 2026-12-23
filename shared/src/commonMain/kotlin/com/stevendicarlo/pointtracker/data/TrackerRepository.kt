package com.stevendicarlo.pointtracker.data

import com.stevendicarlo.pointtracker.domain.Change
import com.stevendicarlo.pointtracker.domain.Game
import com.stevendicarlo.pointtracker.domain.Match
import com.stevendicarlo.pointtracker.domain.Player
import com.stevendicarlo.pointtracker.domain.PlayerChoice
import com.stevendicarlo.pointtracker.domain.TrackerData
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlin.time.Clock

enum class StorageProblem { LOAD_FAILED, SAVE_FAILED }

/**
 * Single source of truth for [TrackerData]. Applies domain edits, publishes the result, and saves every change.
 * Call from the main thread.
 */
class TrackerRepository(
    private val store: TrackerStore,
    private val clock: () -> Long,
) {
    private val _data: MutableStateFlow<TrackerData>
    val data: StateFlow<TrackerData>

    private val _storageProblem = MutableStateFlow<StorageProblem?>(null)
    val storageProblem: StateFlow<StorageProblem?> = _storageProblem.asStateFlow()

    // After a failed load, saving stays off so the unreadable file is never overwritten.
    private val canSave: Boolean

    init {
        val loaded = try {
            store.load() ?: TrackerData()
        } catch (e: TrackerStoreException) {
            null
        }
        canSave = loaded != null
        if (loaded == null) _storageProblem.value = StorageProblem.LOAD_FAILED
        _data = MutableStateFlow(loaded ?: TrackerData())
        data = _data.asStateFlow()
    }

    fun addGame(name: String): Game? = apply(_data.value.addGame(name))

    fun deleteGame(gameId: Long): Boolean = commitIfValid(_data.value.deleteGame(gameId))

    fun deleteMatch(gameId: Long, matchId: Long): Boolean = commitIfValid(_data.value.deleteMatch(gameId, matchId))

    fun startMatch(gameId: Long, choices: List<PlayerChoice>): Match? =
        apply(_data.value.startMatch(gameId, choices, clock()))

    fun addPlayerToMatch(matchId: Long, choice: PlayerChoice): Match? =
        apply(_data.value.addPlayerToMatch(matchId, choice))

    /** Adds a player who hasn't played yet. Returns null for a blank name or one another player uses. */
    fun addPlayer(name: String): Player? = apply(_data.value.addPlayer(name))

    /** Sets or (with null) clears a player's own color, as 0xRRGGBB. Returns false for an unknown player. */
    fun setPlayerColor(playerId: Long, customColor: Int?): Boolean = commitIfValid(_data.value.setPlayerColor(playerId, customColor))

    /** Returns false for an unknown player, a blank name, or a name another player uses. */
    fun renamePlayer(playerId: Long, name: String): Boolean = commitIfValid(_data.value.renamePlayer(playerId, name))

    /** Deletes (hides) or restores a player. Returns false for an unknown player. */
    fun setPlayerDeleted(playerId: Long, deleted: Boolean): Boolean =
        commitIfValid(_data.value.setPlayerDeleted(playerId, deleted))

    private fun commitIfValid(updated: TrackerData?): Boolean {
        if (updated == null) return false
        commit(updated)
        return true
    }

    fun updateMatch(matchId: Long, transform: (Match) -> Match): Boolean {
        val match = _data.value.match(matchId) ?: return false
        commit(_data.value.replaceMatch(transform(match)))
        return true
    }

    private fun <T> apply(change: Change<T>?): T? {
        if (change == null) return null
        commit(change.data)
        return change.result
    }

    private fun commit(data: TrackerData) {
        if (data == _data.value) return
        _data.value = data
        if (!canSave) return
        try {
            store.save(data)
            if (_storageProblem.value == StorageProblem.SAVE_FAILED) _storageProblem.value = null
        } catch (e: TrackerStoreException) {
            _storageProblem.value = StorageProblem.SAVE_FAILED
        }
    }

    companion object {
        /** Opens the app's repository, stored as a JSON file in [storageDirectory]. */
        fun open(storageDirectory: String): TrackerRepository = TrackerRepository(
            store = JsonFileTrackerStore(kotlinx.io.files.Path(storageDirectory, "point_tracker.json")),
            clock = { Clock.System.now().toEpochMilliseconds() },
        )

        /** Opens an empty repository that is never persisted. */
        fun inMemory(): TrackerRepository = TrackerRepository(
            store = InMemoryTrackerStore(),
            clock = { Clock.System.now().toEpochMilliseconds() },
        )
    }
}
