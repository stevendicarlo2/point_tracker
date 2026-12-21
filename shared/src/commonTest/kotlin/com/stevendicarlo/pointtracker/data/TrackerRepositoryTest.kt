package com.stevendicarlo.pointtracker.data

import com.stevendicarlo.pointtracker.domain.TrackerData
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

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
