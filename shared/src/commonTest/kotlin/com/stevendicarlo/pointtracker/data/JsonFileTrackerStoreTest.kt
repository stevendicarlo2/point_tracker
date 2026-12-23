package com.stevendicarlo.pointtracker.data

import com.stevendicarlo.pointtracker.domain.PlayerChoice
import com.stevendicarlo.pointtracker.domain.TrackerData
import kotlinx.io.buffered
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlinx.io.files.SystemTemporaryDirectory
import kotlinx.io.writeString
import kotlin.random.Random
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class JsonFileTrackerStoreTest {

    private val directory = Path(SystemTemporaryDirectory, "point_tracker_test_${Random.nextLong().toULong()}")
    private val file = Path(directory, "data.json")
    private val store = JsonFileTrackerStore(file)

    @Test
    fun loadReturnsNullWhenNothingSaved() {
        assertNull(store.load())
    }

    @Test
    fun savedDataLoadsBackUnchanged() {
        val data = TrackerData().addGame("Hearts")!!.data
            .startMatch(1, listOf(PlayerChoice.New("Ada"), PlayerChoice.New("Grace")), 1_000)!!.data
            .let { it.replaceMatch(it.matches.single().withScore(0, 1, -3).withNewRound()) }
            .setPlayerColor(2, 0x123456)!!
            .setPlayerDeleted(1, deleted = true)!!

        store.save(data)

        assertEquals(data, JsonFileTrackerStore(file).load())
    }

    @Test
    fun deletedGameAndMatchIdsAreNotReusedAfterReload() {
        val repository = TrackerRepository(store, clock = { 0 })
        val game = assertNotNull(repository.addGame("Hearts"))
        val players = listOf(PlayerChoice.New("Ada"))
        val match = assertNotNull(repository.startMatch(game.id, players))
        assertTrue(repository.deleteGame(game.id))

        val reloaded = TrackerRepository(JsonFileTrackerStore(file), clock = { 0 })
        val newGame = assertNotNull(reloaded.addGame("Spades"))
        val newMatch = assertNotNull(reloaded.startMatch(newGame.id, players))
        assertTrue(newGame.id > game.id)
        assertTrue(newMatch.id > match.id)
    }

    @Test
    fun unreadableFileFailsLoudly() {
        SystemFileSystem.createDirectories(directory)
        SystemFileSystem.sink(file).buffered().use { it.writeString("{ not json") }

        assertFailsWith<TrackerStoreException> { store.load() }
    }

    @Test
    fun playersSavedWithoutAColorGetOneOnLoad() {
        SystemFileSystem.createDirectories(directory)
        SystemFileSystem.sink(file).buffered().use {
            it.writeString(
                """{"version":1,"games":[],"matches":[],
                "players":[{"id":2,"name":"Grace"},{"id":1,"name":"Ada"},{"id":3,"name":"Linus","colorIndex":0}]}""",
            )
        }

        val players = store.load()!!.players.associate { it.name to it.colorIndex }

        assertEquals(mapOf("Ada" to 0, "Grace" to 1, "Linus" to 0), players)
    }
}
