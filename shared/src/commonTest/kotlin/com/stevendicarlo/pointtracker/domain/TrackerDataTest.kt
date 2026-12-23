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
        assertEquals(listOf(Player(1, "Ada", 0), Player(2, "Grace", 1)), match.data.players)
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

    @Test
    fun newPlayersGetTheLeastUsedColor() {
        val existing = (0 until PLAYER_COLOR_COUNT).map { Player(it + 1L, "P$it", it) } +
            listOf(Player(100, "Again0", 0), Player(101, "Again2", 2))
        val data = TrackerData(games = listOf(Game(1, "Hearts")), players = existing)

        val match = data.startMatch(1, listOf(PlayerChoice.New("Ada"), PlayerChoice.New("Grace")), 0)!!

        assertEquals(listOf(1, 3), match.data.players.takeLast(2).map { it.colorIndex })
    }

    @Test
    fun playersAreOrderedByMatchesPlayedThenAlphabetically() {
        val data = TrackerData(
            games = listOf(Game(1, "Hearts"), Game(2, "Spades")),
            players = listOf(Player(1, "linus", 0), Player(2, "Grace", 1), Player(3, "Ada", 2), Player(4, "Alan", 3)),
            matches = listOf(
                Match(1, 1, 0, listOf(1, 2), listOf(listOf(null, null))),
                Match(2, 2, 0, listOf(1, 4), listOf(listOf(null, null))),
            ),
        )

        assertEquals(listOf("linus", "Alan", "Grace", "Ada"), data.playersByMatchesPlayed().map { it.name })
    }

    @Test
    fun standingsThroughARoundCountOnlyThoseRoundsAndBlankIsNotPlayed() {
        val match = Match(
            1, 1, 0, listOf(1, 2, 3),
            listOf(listOf(5, 9, 0), listOf(null, 0, 2), listOf(10, null, null), listOf(null, null, null)),
        )

        assertEquals(listOf(1, 0, 2), match.standingsThrough(2))
        assertEquals(listOf(15, 9, 2), match.totalsThrough(3))
        assertEquals(listOf(1, 2, 2), match.latestRoundPlayedThrough(2), "An explicit 0 counts as played")
        assertEquals(listOf(3, 2, 2), match.latestRoundPlayedThrough(4), "Blank rounds don't count")
        assertEquals(listOf(0, 0, 0), match.latestRoundPlayedThrough(0))
        assertEquals(listOf(0, 1, 2), match.standingsThrough(3))
        assertEquals(setOf(1), match.leaderColumnsThrough(2))
    }

    @Test
    fun renamingKeepsHistoryAndRejectsBlankOrTakenNames() {
        val data = TrackerData().addGame("Hearts")!!.data
            .startMatch(1, listOf(PlayerChoice.New("Ada"), PlayerChoice.New("Grace")), 0)!!.data
            .setPlayerDeleted(2, deleted = true)!!

        val renamed = data.renamePlayer(1, "  Ada L ")!!

        assertEquals("Ada L", renamed.player(1)?.name)
        assertEquals(listOf(1L, 2L), renamed.matches.single().playerIds)
        assertNull(data.renamePlayer(1, " "))
        assertNull(data.renamePlayer(1, "grace"), "Deleted players' names stay taken")
        assertEquals(data, data.renamePlayer(1, "ada")!!.renamePlayer(1, "Ada"), "Changing only case is allowed")
    }

    @Test
    fun deletedPlayersKeepTheirMatchesAndAreRestoredByPlayingAgain() {
        val data = TrackerData().addGame("Hearts")!!.data
            .startMatch(1, listOf(PlayerChoice.New("Ada")), 0)!!.data
            .setPlayerDeleted(1, deleted = true)!!

        assertEquals(listOf(1L), data.matches.single().playerIds)

        val replayed = data.startMatch(1, listOf(PlayerChoice.New("ada")), 0)!!.data

        assertEquals(listOf(Player(1, "Ada", 0)), replayed.players)
    }
}
