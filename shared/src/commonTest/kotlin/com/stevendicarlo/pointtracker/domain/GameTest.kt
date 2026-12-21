package com.stevendicarlo.pointtracker.domain

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

class GameTest {

    @Test
    fun addPlayerTrimsNameAndAssignsIncreasingIds() {
        val game = Game().addPlayer("  Ada ").addPlayer("Grace")

        assertEquals(listOf(Player(1, "Ada"), Player(2, "Grace")), game.players)
    }

    @Test
    fun addPlayerRejectsBlankName() {
        assertFailsWith<IllegalArgumentException> { Game().addPlayer("   ") }
    }

    @Test
    fun adjustScoreChangesOnlyTargetPlayer() {
        val game = Game().addPlayer("Ada").addPlayer("Grace").adjustScore(2, 5).adjustScore(2, -2)

        assertEquals(listOf(0, 3), game.players.map { it.score })
    }

    @Test
    fun adjustScoreRejectsUnknownPlayer() {
        assertFailsWith<IllegalArgumentException> { Game().adjustScore(1, 1) }
    }

    @Test
    fun leaderIdsIncludesAllPlayersTiedForTopScore() {
        val game = Game().addPlayer("Ada").addPlayer("Grace").addPlayer("Linus")
            .adjustScore(1, 4).adjustScore(3, 4)

        assertEquals(setOf(1, 3), game.leaderIds)
    }

    @Test
    fun leaderIdsIsEmptyWhenEveryoneIsTied() {
        val game = Game().addPlayer("Ada").addPlayer("Grace").adjustScore(1, 2).adjustScore(2, 2)

        assertEquals(emptySet(), game.leaderIds)
    }

    @Test
    fun resetScoresKeepsPlayers() {
        val game = Game().addPlayer("Ada").adjustScore(1, 7).resetScores()

        assertEquals(listOf(Player(1, "Ada", 0)), game.players)
    }
}
