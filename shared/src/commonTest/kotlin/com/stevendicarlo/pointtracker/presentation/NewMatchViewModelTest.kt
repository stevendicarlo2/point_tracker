package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.FakeTrackerStore
import com.stevendicarlo.pointtracker.data.TrackerRepository
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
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
    fun typingASavedNameIsAConflictThatCanSelectTheExistingPlayer() {
        NewMatchViewModel(repository, gameId = 1).apply { addPlayer("Ada"); start() }
        val viewModel = NewMatchViewModel(repository, gameId = 1)

        viewModel.addPlayer("Grace")
        assertFalse(viewModel.addPlayer("ada"), "A saved player is never picked silently")
        assertNull(viewModel.nameConflict("grace"), "Names typed during setup aren't saved players")
        val conflict = assertNotNull(viewModel.nameConflict(" ada "))
        assertEquals(NameConflict("ada", ExistingPlayer(1, "Ada", PlayerColor.forIndex(0), 1, false), ExistingPlayerOption.ADD), conflict)
        assertTrue(viewModel.useExistingPlayer(conflict))
        assertEquals(ExistingPlayerOption.ALREADY_PLAYING, viewModel.nameConflict("Ada")?.option)
        assertFalse(viewModel.useExistingPlayer(conflict), "No longer current once selected")

        val state = viewModel.currentState
        assertEquals(listOf("Grace", "Ada"), state.selectedPlayers.map { it.name })
        assertEquals(listOf("Ada" to true, "Grace" to true), state.options.map { it.name to it.isSelected })

        viewModel.togglePlayer(state.options[0].key)
        assertEquals(listOf("Grace"), viewModel.currentState.selectedPlayers.map { it.name })
    }

    @Test
    fun typedNamesStayListedWhenUncheckedAndCanBeCheckedAgain() {
        val viewModel = NewMatchViewModel(repository, gameId = 1)
        viewModel.addPlayer("Grace")
        viewModel.addPlayer("Ada")
        val grace = viewModel.currentState.options.single { it.name == "Grace" }

        viewModel.togglePlayer(grace.key)
        assertEquals(listOf("Ada" to true, "Grace" to false), viewModel.currentState.options.map { it.name to it.isSelected })
        assertEquals(listOf("Ada"), viewModel.currentState.selectedPlayers.map { it.name })

        viewModel.togglePlayer(grace.key)
        assertEquals(listOf("Ada", "Grace"), viewModel.currentState.selectedPlayers.map { it.name })
        assertEquals(emptyList(), repository.data.value.players, "Typed names are still only saved on start")
    }

    @Test
    fun optionsListTheMostPlayedFirstThenAlphabetically() {
        NewMatchViewModel(repository, gameId = 1).apply { addPlayer("Linus"); addPlayer("Grace"); start() }
        NewMatchViewModel(repository, gameId = 1).apply { addExisting("Linus"); start() }
        val viewModel = NewMatchViewModel(repository, gameId = 1)
        viewModel.addPlayer("Ada")

        assertEquals(listOf("Linus", "Grace", "Ada"), viewModel.currentState.options.map { it.name })
    }

    @Test
    fun deletedPlayersAreOnlyListedOnceRestoredFromAConflict() {
        NewMatchViewModel(repository, gameId = 1).apply { addPlayer("Ada"); addPlayer("Grace"); start() }
        repository.setPlayerDeleted(1, deleted = true)
        val viewModel = NewMatchViewModel(repository, gameId = 1)

        assertEquals(listOf("Grace"), viewModel.currentState.options.map { it.name })

        val conflict = assertNotNull(viewModel.nameConflict("ada"))
        assertEquals(ExistingPlayerOption.RESTORE, conflict.option)
        assertTrue(viewModel.useExistingPlayer(conflict))
        assertTrue(repository.data.value.player(1)!!.isDeleted, "Only restored when the match starts")
        val ada = viewModel.currentState.options.single { it.name == "Ada" }
        viewModel.togglePlayer(ada.key)

        assertEquals(listOf("Ada" to false, "Grace" to false), viewModel.currentState.options.map { it.name to it.isSelected })
    }

    @Test
    fun movingASelectedPlayerChangesTheColumnOrder() {
        val viewModel = NewMatchViewModel(repository, gameId = 1)
        viewModel.addPlayer("Ada")
        viewModel.addPlayer("Grace")
        viewModel.addPlayer("Linus")

        viewModel.movePlayer(from = 2, to = 0)
        viewModel.movePlayer(from = 1, to = 2)

        assertEquals(listOf("Linus", "Grace", "Ada"), viewModel.currentState.selectedPlayers.map { it.name })
        val matchId = viewModel.start()!!
        val match = repository.data.value.match(matchId)!!
        assertEquals(listOf("Linus", "Grace", "Ada"), match.playerIds.map { repository.data.value.player(it)?.name })
    }

    @Test
    fun typedNamesGetTheirColorRightAwayAndAreSavedWithIt() {
        NewMatchViewModel(repository, gameId = 1).apply { addPlayer("Ada"); start() }
        val viewModel = NewMatchViewModel(repository, gameId = 1)

        viewModel.addPlayer("Grace")
        viewModel.addPlayer("Linus")

        val selected = viewModel.currentState.selectedPlayers
        assertEquals(listOf(PlayerColor.forIndex(1), PlayerColor.forIndex(2)), selected.map { it.color }, "Ada already has color 0")

        viewModel.togglePlayer(selected[0].key)
        viewModel.start()
        assertEquals(2, repository.data.value.playerNamed("Linus")?.colorIndex, "Kept even though Grace wasn't saved")
    }

    @Test
    fun aNewPlayersColorIsSavedOnStartButASavedPlayersChangesRightAway() {
        NewMatchViewModel(repository, gameId = 1).apply { addPlayer("Ada"); start() }
        val viewModel = NewMatchViewModel(repository, gameId = 1)
        viewModel.addExisting("Ada")
        viewModel.addPlayer("Grace")
        val (ada, grace) = viewModel.currentState.selectedPlayers
        val teal = PlayerColor(12, 200, 99)
        val plum = PlayerColor(120, 40, 99)

        viewModel.setPlayerColor(ada.key, teal)
        viewModel.setPlayerColor(grace.key, plum)

        assertEquals(listOf(teal, plum), viewModel.currentState.selectedPlayers.map { it.color })
        assertEquals(listOf(teal), PlayersViewModel(repository).currentState.players.map { it.color }, "Grace isn't saved yet")

        viewModel.start()
        assertEquals(plum, PlayersViewModel(repository).currentState.players.single { it.name == "Grace" }.color)
    }

    @Test
    fun suggestionsMatchAnyPartOfTheNameAndSkipSelectedPlayers() {
        NewMatchViewModel(repository, gameId = 1).apply { addPlayer("Margaret"); addPlayer("Grace"); addPlayer("Alan"); start() }
        val viewModel = NewMatchViewModel(repository, gameId = 1)

        assertEquals(listOf("Alan", "Grace", "Margaret"), viewModel.suggestions("A").map { it.name })
        assertEquals(listOf("Margaret"), viewModel.suggestions("gar").map { it.name })
        assertEquals(emptyList(), viewModel.suggestions("  "))

        viewModel.togglePlayer(viewModel.suggestions("gar").single().key)
        assertEquals(emptyList(), viewModel.suggestions("gar"), "Already selected")
    }

    @Test
    fun allPlayersCanBeSearched() {
        NewMatchViewModel(repository, gameId = 1).apply { addPlayer("Margaret"); addPlayer("Grace"); start() }
        val viewModel = NewMatchViewModel(repository, gameId = 1)
        viewModel.addPlayer("Ada")

        assertEquals(listOf("Grace", "Margaret", "Ada"), viewModel.optionsMatching("").map { it.name })
        assertEquals(listOf("Ada"), viewModel.optionsMatching("AD").map { it.name })
        assertEquals(listOf("Margaret"), viewModel.optionsMatching("garet").map { it.name })
    }

    @Test
    fun eitherPlayerCanTakeAnotherNameToResolveAConflict() {
        NewMatchViewModel(repository, gameId = 1).apply { addPlayer("Ada"); start() }
        val viewModel = NewMatchViewModel(repository, gameId = 1)
        val conflict = assertNotNull(viewModel.nameConflict("Ada"))

        assertEquals(NameProblem.BLANK, viewModel.problemWithNewName("  "))
        assertEquals(NameProblem.TAKEN, viewModel.problemWithNewName("ADA"))
        assertFalse(viewModel.addUnderNewName(conflict, "ada"))
        assertTrue(viewModel.addUnderNewName(conflict, "Ada L"))
        assertEquals(NameProblem.TAKEN, viewModel.problemWithNewName("ada l"), "Names typed during setup are taken too")

        assertTrue(viewModel.renameExistingPlayer(conflict, "Ada K"))
        assertEquals("Ada K", repository.data.value.player(1)?.name, "Renamed right away, like a color change")
        assertEquals(listOf("Ada L", "Ada"), viewModel.currentState.selectedPlayers.map { it.name })
        assertFalse(viewModel.renameExistingPlayer(conflict, "Ada Z"), "Ada K no longer has the typed name")

        viewModel.start()
        assertEquals(listOf("Ada K", "Ada L", "Ada"), repository.data.value.players.map { it.name })
    }

    @Test
    fun renamingASelectedDeletedPlayerKeepsThemSelectedAndRestoresThemOnStart() {
        NewMatchViewModel(repository, gameId = 1).apply { addPlayer("Ada"); start() }
        repository.setPlayerDeleted(1, deleted = true)
        val viewModel = NewMatchViewModel(repository, gameId = 1)
        viewModel.addExisting("Ada")

        val conflict = assertNotNull(viewModel.nameConflict("Ada"))
        assertEquals(ExistingPlayerOption.ALREADY_PLAYING, conflict.option)
        assertFalse(viewModel.useExistingPlayer(conflict))
        assertTrue(viewModel.renameExistingPlayer(conflict, "Ada K"))
        assertEquals(listOf("Ada K", "Ada"), viewModel.currentState.selectedPlayers.map { it.name })

        viewModel.start()
        assertEquals(listOf("Ada K" to false, "Ada" to false), repository.data.value.players.map { it.name to it.isDeleted })
    }

    private fun NewMatchViewModel.addExisting(name: String) {
        assertTrue(useExistingPlayer(assertNotNull(nameConflict(name))))
    }
}
