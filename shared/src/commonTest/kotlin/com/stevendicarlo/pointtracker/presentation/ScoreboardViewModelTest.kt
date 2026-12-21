package com.stevendicarlo.pointtracker.presentation

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class ScoreboardViewModelTest {

    @Test
    fun actionsPublishUpdatedState() {
        val viewModel = ScoreboardViewModel()

        assertTrue(viewModel.addPlayer("Ada"))
        assertTrue(viewModel.addPlayer("Grace"))
        viewModel.adjustScore(playerId = 2, delta = 3)

        val state = viewModel.state.value
        assertEquals(listOf("Ada" to 0, "Grace" to 3), state.players.map { it.name to it.score })
        assertEquals(setOf(2), state.leaderIds)
    }

    @Test
    fun blankNameIsRejectedWithoutChangingState() {
        val viewModel = ScoreboardViewModel()

        assertFalse(viewModel.addPlayer(" "))
        assertEquals(ScoreboardState(), viewModel.state.value)
    }
}
