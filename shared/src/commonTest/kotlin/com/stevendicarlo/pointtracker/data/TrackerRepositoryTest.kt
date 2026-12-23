package com.stevendicarlo.pointtracker.data

import com.stevendicarlo.pointtracker.domain.PlayerChoice
import com.stevendicarlo.pointtracker.domain.TrackerData
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class FakeTrackerStore(
    var saved: TrackerData? = null,
    private val failLoad: Boolean = false,
    var failSave: Boolean = false,
) : TrackerStore {
    var saveCount = 0

    override fun load(): TrackerData? = if (failLoad) throw TrackerStoreException("boom") else saved

    override fun save(data: TrackerData) {
        if (failSave) throw TrackerStoreException("boom")
        saveCount++
        saved = data
    }
}

class TrackerRepositoryTest {

    @Test
    fun changesArePublishedAndSaved() {
        val store = FakeTrackerStore()
        val repository = TrackerRepository(store, clock = { 0 })

        repository.addGame("Hearts")

        assertEquals(repository.data.value, store.saved)
        assertEquals(listOf("Hearts"), store.saved?.games?.map { it.name })
        assertNull(repository.storageProblem.value)
    }

    @Test
    fun deletingAGameSavesOneSnapshotWithoutItsMatchesAndKeepsPlayers() {
        val store = FakeTrackerStore()
        val repository = TrackerRepository(store, clock = { 0 })
        val hearts = assertNotNull(repository.addGame("Hearts")).id
        val spades = assertNotNull(repository.addGame("Spades")).id
        assertNotNull(repository.startMatch(hearts, listOf(PlayerChoice.New("Ada"))))
        assertNotNull(repository.startMatch(hearts, listOf(PlayerChoice.New("Grace"))))
        val retained = assertNotNull(repository.startMatch(spades, listOf(PlayerChoice.New("Ada"))))
        val players = repository.data.value.players
        val savesBeforeDelete = store.saveCount

        assertTrue(repository.deleteGame(hearts))
        assertFalse(repository.deleteGame(hearts))

        val reloaded = TrackerRepository(store, clock = { 0 }).data.value
        assertEquals(savesBeforeDelete + 1, store.saveCount)
        assertEquals(repository.data.value, reloaded)
        assertEquals(listOf(spades), reloaded.games.map { it.id })
        assertEquals(listOf(retained), reloaded.matches)
        assertEquals(players, reloaded.players)
        assertEquals(mapOf(retained.playerIds.single() to 1), reloaded.matchCounts())
    }

    @Test
    fun deletingAMatchOnlyRemovesThatMatchFromItsGame() {
        val store = FakeTrackerStore()
        val repository = TrackerRepository(store, clock = { 0 })
        val hearts = assertNotNull(repository.addGame("Hearts")).id
        val spades = assertNotNull(repository.addGame("Spades")).id
        val players = listOf(PlayerChoice.New("Ada"))
        val removed = assertNotNull(repository.startMatch(hearts, players))
        val retained = assertNotNull(repository.startMatch(hearts, players))
        val unrelated = assertNotNull(repository.startMatch(spades, players))
        val before = repository.data.value
        val savesBeforeDelete = store.saveCount

        assertFalse(repository.deleteMatch(spades, removed.id))
        assertEquals(before, repository.data.value)
        assertTrue(repository.deleteMatch(hearts, removed.id))
        assertFalse(repository.deleteMatch(hearts, removed.id))

        assertEquals(savesBeforeDelete + 1, store.saveCount)
        assertEquals(before.copy(matches = listOf(retained, unrelated)), repository.data.value)
        assertEquals(repository.data.value, store.saved)
    }

    @Test
    fun failedLoadIsReportedAndNeverOverwritesTheFile() {
        val store = FakeTrackerStore(failLoad = true)
        val repository = TrackerRepository(store, clock = { 0 })

        repository.addGame("Hearts")

        assertEquals(StorageProblem.LOAD_FAILED, repository.storageProblem.value)
        assertEquals(0, store.saveCount)
    }

    @Test
    fun saveFailureIsReportedUntilASaveSucceeds() {
        val store = FakeTrackerStore(failSave = true)
        val repository = TrackerRepository(store, clock = { 0 })

        repository.addGame("Hearts")
        assertEquals(StorageProblem.SAVE_FAILED, repository.storageProblem.value)

        store.failSave = false
        repository.addGame("Spades")
        assertNull(repository.storageProblem.value)
    }
}
