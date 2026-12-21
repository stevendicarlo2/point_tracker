package com.stevendicarlo.pointtracker.domain

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull

class TrackerDataTest {

    @Test
    fun addGameTrimsAndRejectsBlankOrDuplicateNames() {
        val data = TrackerData().addGame("  Hearts ")!!.data

        assertEquals(listOf(Game(1, "Hearts")), data.games)
        assertNull(data.addGame("   "))
        assertNull(data.addGame("hearts"))
    }

    @Test
    fun startMatchCreatesNewPlayersReusesExistingNamesAndKeepsChoiceOrder() {
        val withAda = TrackerData().addGame("Hearts")!!.data
            .startMatch(1, listOf(PlayerChoice.New("Ada")), nowEpochMillis = 0)!!.data

        val change = withAda.startMatch(
            gameId = 1,
            choices = listOf(PlayerChoice.New("Grace"), PlayerChoice.New("ada"), PlayerChoice.Existing(1)),
            nowEpochMillis = 0,
        )
        assertNull(change, "'ada' and player 1 are the same person")

        val match = withAda.startMatch(1, listOf(PlayerChoice.New("Grace"), PlayerChoice.New(" ada ")), 42)!!
        assertEquals(listOf(Player(1, "Ada"), Player(2, "Grace")), match.data.players)
        assertEquals(listOf(2L, 1L), match.result.playerIds)
        assertEquals(listOf(listOf<Int?>(null, null)), match.result.rounds)
        assertEquals(42, match.result.createdAtEpochMillis)
    }

    @Test
    fun startMatchRejectsUnknownGameAndEmptyPlayers() {
        val data = TrackerData().addGame("Hearts")!!.data

        assertNull(data.startMatch(99, listOf(PlayerChoice.New("Ada")), 0))
        assertNull(data.startMatch(1, emptyList(), 0))
        assertNull(data.startMatch(1, listOf(PlayerChoice.Existing(5)), 0))
    }

    @Test
    fun totalsIgnoreBlankCellsAndLeadersExcludeFullTies() {
        val match = Match(1, 1, 0, listOf(1, 2, 3), listOf(listOf(5, null, 5), listOf(-2, 3, null)))

        assertEquals(listOf(3, 3, 5), match.totals)
        assertEquals(setOf(2), match.leaderColumns)
        assertEquals(emptySet(), match.copy(rounds = listOf(listOf(1, 1, 1))).leaderColumns)
    }

    @Test
    fun dataRejectsMatchesReferencingUnknownPlayers() {
        assertFailsWith<IllegalArgumentException> {
            TrackerData(
                games = listOf(Game(1, "Hearts")),
                matches = listOf(Match(1, 1, 0, listOf(7), listOf(listOf(null)))),
            )
        }
    }
}
