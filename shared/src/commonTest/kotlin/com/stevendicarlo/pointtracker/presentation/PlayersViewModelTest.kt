package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.FakeTrackerStore
import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.PlayerChoice
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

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
        assertEquals(picked, assertNotNull(MatchViewModel(repository, matchId = 1).currentState).players[1].color)

        viewModel.resetColor(playerId = 2)

        assertEquals(assigned to false, viewModel.currentState.players.single { it.name == "Grace" }.let { it.color to it.hasCustomColor })
    }

    @Test
    fun deletedPlayersMoveToTheirOwnListAndCanBeRestored() {
        viewModel.delete(playerId = 1)

        assertEquals(listOf("Grace"), viewModel.currentState.players.map { it.name })
        assertEquals(listOf("Ada"), viewModel.currentState.deletedPlayers.map { it.name })
        assertEquals(emptyList(), assertNotNull(MatchViewModel(repository, matchId = 1).currentState).addablePlayers)

        viewModel.restore(playerId = 1)

        assertEquals(listOf("Ada", "Grace"), viewModel.currentState.players.map { it.name })
    }

    @Test
    fun playersCanBeAddedBeforeTheyPlayButNamesStayUnique() {
        assertTrue(viewModel.add("Linus"))
        assertFalse(viewModel.add("grace"), "Already a player")
        assertFalse(viewModel.add("  "))

        val linus = viewModel.currentState.players.single { it.name == "Linus" }
        assertEquals(0, linus.matchCount)
        assertEquals(PlayerColor.forIndex(2), linus.color, "Next least used color after Ada and Grace")
    }

    @Test
    fun addingATakenNameCanRestoreADeletedPlayerOrRenameEitherPlayer() {
        viewModel.delete(playerId = 1)

        val grace = assertNotNull(viewModel.nameConflict("GRACE"))
        assertEquals(ExistingPlayerOption.ALREADY_LISTED, grace.option)
        assertFalse(viewModel.useExistingPlayer(grace))
        assertTrue(viewModel.renameExistingPlayer(grace, "Grace H"))

        val ada = assertNotNull(viewModel.nameConflict("ada"))
        assertEquals(ExistingPlayerOption.RESTORE, ada.option)
        assertTrue(ada.existing.isDeleted)
        assertTrue(viewModel.useExistingPlayer(ada))
        assertTrue(viewModel.addUnderNewName(assertNotNull(viewModel.nameConflict("Ada")), "Ada L"))

        assertEquals(listOf("Ada", "Grace H", "Ada L", "GRACE"), viewModel.currentState.players.map { it.name })
        assertEquals(emptyList(), viewModel.currentState.deletedPlayers)
    }

    @Test
    fun searchNarrowsBothListsByAnyPartOfTheName() {
        viewModel.add("Margaret")
        viewModel.delete(playerId = 2)

        val found = viewModel.matching(" AR ")
        assertEquals(listOf("Margaret"), found.players.map { it.name })
        assertEquals(emptyList(), found.deletedPlayers.map { it.name })
        assertEquals(listOf("Grace"), viewModel.matching("gr").deletedPlayers.map { it.name })
        assertEquals(viewModel.currentState, viewModel.matching(""))
    }
}
