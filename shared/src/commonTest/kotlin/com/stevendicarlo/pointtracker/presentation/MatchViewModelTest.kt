package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.FakeTrackerStore
import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.PlayerChoice
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class MatchViewModelTest {

    private val repository = TrackerRepository(FakeTrackerStore(), clock = { 0 }).apply {
        addGame("Hearts")
        startMatch(1, listOf(PlayerChoice.New("Ada"), PlayerChoice.New("Grace")))
    }
    private val viewModel = MatchViewModel(repository, matchId = 1)

    @Test
    fun scoresUpdateCellsAndTotals() {
        assertTrue(viewModel.setScore(round = 0, column = 1, text = "7"))
        assertTrue(viewModel.setScore(round = 0, column = 0, text = "-2"))

        val state = viewModel.currentState
        assertEquals(listOf("Ada", "Grace"), state.playerNames)
        assertEquals(listOf(RoundRow(1, listOf("-2", "7"))), state.rounds)
        assertEquals(listOf(TotalCell(-2, isLeader = false), TotalCell(7, isLeader = true)), state.totals)
    }

    @Test
    fun blankClearsACellAndInvalidTextChangesNothing() {
        viewModel.setScore(0, 0, "5")

        assertFalse(viewModel.setScore(0, 0, "-"))
        assertFalse(viewModel.setScore(0, 0, "1.5"))
        assertEquals("5", viewModel.currentState.rounds[0].cells[0])

        assertTrue(viewModel.setScore(0, 0, ""))
        assertEquals("", viewModel.currentState.rounds[0].cells[0])
    }

    @Test
    fun cellTextIsTheNormalizedSavedScore() {
        viewModel.setScore(0, 0, "007")
        viewModel.setScore(0, 1, "-0")

        assertEquals("7", viewModel.cellText(0, 0))
        assertEquals("0", viewModel.cellText(0, 1))
        viewModel.addRound()
        assertEquals("", viewModel.cellText(1, 0))
    }

    @Test
    fun advanceMovesAcrossThenDownAddingARoundAtTheEnd() {
        assertEquals(CellPosition(0, 1), viewModel.advance(0, 0))
        assertEquals(1, viewModel.currentState.rounds.size)

        assertEquals(CellPosition(1, 0), viewModel.advance(0, 1))
        assertEquals(2, viewModel.currentState.rounds.size)

        viewModel.addRound()
        assertEquals(CellPosition(2, 0), viewModel.advance(1, 1))
        assertEquals(3, viewModel.currentState.rounds.size, "No round is added when one already exists")
    }

    @Test
    fun partialInputIsAcceptedWhileTyping() {
        assertTrue(viewModel.isAcceptableInput("-"))
        assertTrue(viewModel.isAcceptableInput(""))
        assertFalse(viewModel.isAcceptableInput("1a"))
    }
}
