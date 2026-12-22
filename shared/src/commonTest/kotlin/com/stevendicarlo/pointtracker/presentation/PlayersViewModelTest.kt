package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.FakeTrackerStore
import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.PlayerChoice
import kotlin.test.Test
import kotlin.test.assertEquals

class PlayersViewModelTest {

    private val repository = TrackerRepository(FakeTrackerStore(), clock = { 0 }).apply {
        addGame("Hearts")
        startMatch(1, listOf(PlayerChoice.New("Ada"), PlayerChoice.New("Grace")))
    }
    private val viewModel = PlayersViewModel(repository)

    @Test
    fun aPickedColorReplacesTheAssignedOneEverywhereUntilReset() {
        val assigned = viewModel.currentState.players.single { it.name == "Grace" }.color
        val picked = PlayerColor(12, 200, 99)

        viewModel.setColor(playerId = 2, color = picked)

        val grace = viewModel.currentState.players.single { it.name == "Grace" }
        assertEquals(picked to true, grace.color to grace.hasCustomColor)
        assertEquals(picked, MatchViewModel(repository, matchId = 1).currentState.players[1].color)

        viewModel.resetColor(playerId = 2)

        assertEquals(assigned to false, viewModel.currentState.players.single { it.name == "Grace" }.let { it.color to it.hasCustomColor })
    }

    @Test
    fun deletedPlayersMoveToTheirOwnListAndCanBeRestored() {
        viewModel.delete(playerId = 1)

        assertEquals(listOf("Grace"), viewModel.currentState.players.map { it.name })
        assertEquals(listOf("Ada"), viewModel.currentState.deletedPlayers.map { it.name })
        assertEquals(emptyList(), MatchViewModel(repository, matchId = 1).currentState.addablePlayers)

        viewModel.restore(playerId = 1)

        assertEquals(listOf("Ada", "Grace"), viewModel.currentState.players.map { it.name })
    }
}
