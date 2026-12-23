package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.data.FakeTrackerStore
import com.stevendicarlo.pointtracker.data.TrackerRepository
import com.stevendicarlo.pointtracker.domain.PlayerChoice
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull

class MatchesViewModelTest {

    private val repository = TrackerRepository(FakeTrackerStore(), clock = { 0 }).apply { addGame("Hearts") }

    /** The listed names, then the "+N more" count. */
    private fun listed(vararg names: String): Pair<List<String>, Int> {
        repository.startMatch(1, names.map { PlayerChoice.New(it) })
        val match = assertNotNull(MatchesViewModel(repository, gameId = 1).currentState).matches.first()
        return match.listedPlayers.map { it.name } to match.morePlayerCount
    }

    @Test
    fun upToFourPlayersAreAllListed() {
        assertEquals(listOf("Ada", "Grace", "Linus", "Alan") to 0, listed("Ada", "Grace", "Linus", "Alan"))
    }

    @Test
    fun moreThanFourListsThreeAndCountsTheRest() {
        assertEquals(listOf("Ada", "Grace", "Linus") to 2, listed("Ada", "Grace", "Linus", "Alan", "Barbara"))
    }
}
