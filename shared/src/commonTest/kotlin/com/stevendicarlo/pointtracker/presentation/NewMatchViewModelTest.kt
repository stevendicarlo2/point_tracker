package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.FakeTrackerStore
import com.stevendicarlo.pointtracker.data.TrackerRepository
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class NewMatchViewModelTest {

    private val store = FakeTrackerStore()
    private val repository = TrackerRepository(store, clock = { 0 }).apply { addGame("Hearts") }

    @Test
    fun newPlayersAreOnlySavedWhenTheMatchStarts() {
        val viewModel = NewMatchViewModel(repository, gameId = 1)

        assertTrue(viewModel.addPlayer("Ada"))
        assertFalse(viewModel.addPlayer("  "))
        assertEquals(listOf("Ada"), viewModel.currentState.selectedPlayers.map { it.name })
        assertEquals(emptyList(), repository.data.value.players)

        val matchId = viewModel.start()

        assertEquals(1L, matchId)
        assertEquals(listOf("Ada"), store.saved?.players?.map { it.name })
    }

    @Test
    fun typingAPreviousPlayersNameSelectsThatPlayer() {
        NewMatchViewModel(repository, gameId = 1).apply { addPlayer("Ada"); start() }
        val viewModel = NewMatchViewModel(repository, gameId = 1)

        viewModel.addPlayer("Grace")
        viewModel.addPlayer("ada")

        val state = viewModel.currentState
        assertEquals(listOf("Grace", "Ada"), state.selectedPlayers.map { it.name })
        assertEquals(listOf(PlayerOption(1, "Ada", isSelected = true)), state.previousPlayers)

        viewModel.togglePlayer(1)
        assertEquals(listOf("Grace"), viewModel.currentState.selectedPlayers.map { it.name })
    }
}
