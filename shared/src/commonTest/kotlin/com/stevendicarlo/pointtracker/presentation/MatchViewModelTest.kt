package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.FakeTrackerStore
import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.PlayerChoice
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class MatchViewModelTest {

    private val repository = TrackerRepository(FakeTrackerStore(), clock = { 0 }).apply {
        addGame("Hearts")
        startMatch(1, listOf(PlayerChoice.New("Ada"), PlayerChoice.New("Grace")))
    }
    private val viewModel = MatchViewModel(repository, matchId = 1)
    private val state get() = assertNotNull(viewModel.currentState)

    @Test
    fun rematchKeepsTheCurrentPlayerOrderAndLeavesTheOriginalScoresIntact() {
        viewModel.addPlayer("Linus")
        viewModel.movePlayer(from = 2, to = 0)
        repository.setPlayerColor(playerId = 1, customColor = 0xABCDEF)
        viewModel.setScore(0, 0, "12")
        viewModel.addRound()
        val original = state

        val newId = assertNotNull(viewModel.startRematch())
        val rematch = assertNotNull(MatchViewModel(repository, newId).currentState)

        assertNotEquals(1L, newId)
        assertEquals(1L, repository.data.value.match(newId)?.gameId)
        assertEquals(original.players, rematch.players)
        assertEquals(listOf(RoundRow(1, listOf("", "", ""), isDeletable = true)), rematch.rounds)
        assertEquals(original, state)
    }

    @Test
    fun openMatchAndHistoryBecomeUnavailableWhenTheGameIsDeleted() {
        val history = MatchesViewModel(repository, gameId = 1)
        assertTrue(repository.deleteGame(1))

        assertNull(history.currentState)
        assertNull(viewModel.currentState)
        assertFalse(viewModel.setScore(0, 0, "12"))
        assertNull(viewModel.advance(0, 0))
        assertNull(viewModel.startRematch())
    }

    @Test
    fun scoresUpdateCellsAndTotals() {
        assertTrue(viewModel.setScore(round = 0, column = 1, text = "7"))
        assertTrue(viewModel.setScore(round = 0, column = 0, text = "-2"))

        assertEquals(listOf("Ada", "Grace"), state.players.map { it.name })
        assertEquals(listOf(RoundRow(1, listOf("-2", "7"), isDeletable = false)), state.rounds)
        assertEquals(listOf(TotalCell(-2, isLeader = false), TotalCell(7, isLeader = true)), state.totals)
    }

    @Test
    fun blankClearsACellAndInvalidTextChangesNothing() {
        viewModel.setScore(0, 0, "5")

        assertFalse(viewModel.setScore(0, 0, "-"))
        assertFalse(viewModel.setScore(0, 0, "1.5"))
        assertEquals("5", state.rounds[0].cells[0])

        assertTrue(viewModel.setScore(0, 0, ""))
        assertEquals("", state.rounds[0].cells[0])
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
        assertEquals(1, state.rounds.size)

        assertEquals(CellPosition(1, 0), viewModel.advance(0, 1))
        assertEquals(2, state.rounds.size)

        viewModel.addRound()
        assertEquals(CellPosition(2, 0), viewModel.advance(1, 1))
        assertEquals(3, state.rounds.size, "No round is added when one already exists")
    }

    @Test
    fun partialInputIsAcceptedWhileTyping() {
        assertTrue(viewModel.isAcceptableInput("-"))
        assertTrue(viewModel.isAcceptableInput(""))
        assertFalse(viewModel.isAcceptableInput("1a"))
    }

    @Test
    fun movingAPlayerCarriesTheirScoresAndTotal() {
        viewModel.addPlayer("Linus")
        viewModel.setScore(0, 0, "1")
        viewModel.setScore(0, 2, "3")
        viewModel.addRound()
        viewModel.setScore(1, 0, "10")

        viewModel.movePlayer(from = 0, to = 2)

        assertEquals(listOf("Grace", "Linus", "Ada"), state.players.map { it.name })
        assertEquals(listOf(listOf("", "3", "1"), listOf("", "", "10")), state.rounds.map { it.cells })
        assertEquals(listOf(0, 3, 11), state.totals.map { it.points })
    }

    @Test
    fun addingAPlayerMidMatchAppendsABlankColumn() {
        repository.addGame("Spades")
        repository.startMatch(2, listOf(PlayerChoice.New("Linus")))
        viewModel.setScore(0, 0, "4")
        viewModel.addRound()
        assertEquals(listOf("Linus"), state.addablePlayers.map { it.name })

        assertTrue(viewModel.addExistingPlayer(playerId = 3))
        assertTrue(viewModel.addPlayer(" Margaret "))

        assertEquals(listOf("Ada", "Grace", "Linus", "Margaret"), state.players.map { it.name })
        assertEquals(listOf(listOf("4", "", "", ""), listOf("", "", "", "")), state.rounds.map { it.cells })
        assertEquals(emptyList(), state.addablePlayers)
    }

    @Test
    fun midMatchSearchAndSuggestionsOnlyOfferEligiblePlayers() {
        listOf("Zara", "Mara", "Arlo", "Harper", "Oscar", "Darcy", "Archie").forEach { repository.addPlayer(it) }
        repository.startMatch(1, listOf(PlayerChoice.New("Zara")))
        val archie = repository.data.value.players.single { it.name == "Archie" }
        repository.setPlayerDeleted(archie.id, deleted = true)

        assertEquals(listOf("Zara", "Arlo", "Darcy", "Harper", "Mara", "Oscar"), state.addablePlayersMatching(" AR ").map { it.name })
        assertEquals(listOf("Zara", "Arlo", "Darcy", "Harper", "Mara"), state.addablePlayerSuggestions("ar").map { it.name })
        assertEquals(emptyList(), state.addablePlayerSuggestions("  "))
        assertEquals(emptyList(), state.addablePlayersMatching("ada"))
    }

    @Test
    fun removingAPlayerDropsTheirColumnAndScoresButKeepsTheirProfile() {
        viewModel.addPlayer("Linus")
        viewModel.setScore(0, 0, "4")
        viewModel.setScore(0, 1, "7")
        viewModel.setScore(0, 2, "2")
        viewModel.addRound()
        viewModel.setScore(1, 1, "0")

        assertTrue(viewModel.removePlayer(playerId = 2))

        assertEquals(listOf("Ada", "Linus"), state.players.map { it.name })
        assertEquals(listOf(listOf("4", "2"), listOf("", "")), state.rounds.map { it.cells })
        assertEquals(listOf(4, 2), state.totals.map { it.points })
        assertEquals("Grace", repository.data.value.player(2)?.name, "The profile stays")
        assertEquals(listOf("Grace"), state.addablePlayers.map { it.name }, "And can be added back")
        assertFalse(viewModel.removePlayer(playerId = 2), "No longer playing")

        assertTrue(viewModel.removePlayer(playerId = 3))
        assertFalse(state.canRemovePlayers)
        assertFalse(viewModel.removePlayer(playerId = 1), "A match keeps at least one player")
        assertEquals(listOf("Ada"), state.players.map { it.name })
    }

    @Test
    fun midMatchNameConflictsOfferOnlyWhatStillApplies() {
        repository.addPlayer("Linus")
        repository.addPlayer("Barbara")
        repository.setPlayerDeleted(4, deleted = true)

        assertFalse(viewModel.addPlayer("linus"), "A saved player is never added silently")
        assertEquals(ExistingPlayerOption.ADD, viewModel.nameConflict("linus")?.option)
        assertEquals(ExistingPlayerOption.ALREADY_PLAYING, viewModel.nameConflict("ADA")?.option)
        assertFalse(viewModel.useExistingPlayer(assertNotNull(viewModel.nameConflict("Ada"))))

        val barbara = assertNotNull(viewModel.nameConflict("Barbara"))
        assertEquals(ExistingPlayerOption.RESTORE, barbara.option)
        assertTrue(viewModel.useExistingPlayer(barbara))
        assertFalse(repository.data.value.player(4)!!.isDeleted)

        val ada = assertNotNull(viewModel.nameConflict("Ada"))
        assertFalse(viewModel.renameExistingPlayer(ada, "Linus"), "The new name must be free")
        assertTrue(viewModel.renameExistingPlayer(ada, "Ada L"))
        assertTrue(viewModel.addUnderNewName(assertNotNull(viewModel.nameConflict("Linus")), "Linus T"))
        assertEquals(listOf("Ada L", "Grace", "Barbara", "Ada", "Linus T"), state.players.map { it.name })
    }

    @Test
    fun addingSomeoneAlreadyPlayingOrABlankNameIsRejected() {
        assertFalse(viewModel.addPlayer("ada"))
        assertFalse(viewModel.addPlayer("  "))
        assertFalse(viewModel.addExistingPlayer(playerId = 1))
        assertFalse(viewModel.addExistingPlayer(playerId = 99))
        assertEquals(2, state.players.size)
    }

    @Test
    fun standingsListPlayersFromHighestToLowestTotal() {
        viewModel.addPlayer("Linus")
        viewModel.setScore(0, 0, "3")
        viewModel.setScore(0, 1, "8")
        viewModel.setScore(0, 2, "3")

        val standings = state.standings
        assertEquals(listOf("Grace", "Ada", "Linus"), standings.map { it.player.name })
        assertEquals(listOf(8, 3, 3), standings.map { it.points })
        assertEquals(listOf(1, 1, 1), standings.map { it.latestRound })
        assertEquals(listOf(true, false, false), standings.map { it.isLeader })
        assertEquals(PlayerColor.forIndex(1), standings[0].player.color)
    }

    @Test
    fun enteredScoresKeyChangesOnlyWhenAnEnteredScoreChanges() {
        viewModel.setScore(0, 0, "3")
        val key = state.enteredScoresKey

        viewModel.movePlayer(from = 0, to = 1)
        viewModel.addRound()
        viewModel.addPlayer("Linus")
        viewModel.setScore(0, 1, "3")
        assertEquals(key, state.enteredScoresKey, "Same scores, rearranged or padded")

        viewModel.setScore(0, 0, "0")
        assertNotEquals(key, state.enteredScoresKey, "An explicit 0 is an entered score")
    }

    @Test
    fun onlyEmptyRoundsCanBeDeletedAndLaterRoundsMoveUp() {
        assertTrue(state.rounds[0].isDeletable, "An empty round can go even when it's the only one")
        assertTrue(viewModel.deleteRound(0))
        assertEquals(emptyList<RoundRow>(), state.rounds)

        viewModel.addRound()
        viewModel.addRound()
        viewModel.addRound()
        viewModel.setScore(0, 0, "4")
        viewModel.setScore(2, 1, "0")
        assertEquals(listOf(false, true, false), state.rounds.map { it.isDeletable }, "An explicit 0 counts")
        assertFalse(viewModel.deleteRound(2))

        assertTrue(viewModel.deleteRound(1))
        val rounds = state.rounds
        assertEquals(listOf(1, 2), rounds.map { it.number })
        assertEquals(listOf("", "0"), rounds[1].cells)
    }
}
