package com.stevendicarlo.pointtracker.domain

data class Player(
    val id: Int,
    val name: String,
    val score: Int = 0,
)

/** An in-person game session. All operations return a new [Game]; instances are immutable. */
data class Game(val players: List<Player> = emptyList()) {

    /** Ids of the players with the highest score, or empty when every player is tied. */
    val leaderIds: Set<Int>
        get() {
            val top = players.maxOfOrNull { it.score } ?: return emptySet()
            if (players.all { it.score == top }) return emptySet()
            return players.filter { it.score == top }.mapTo(mutableSetOf()) { it.id }
        }

    fun addPlayer(name: String): Game {
        val trimmed = name.trim()
        require(trimmed.isNotEmpty()) { "Player name must not be blank" }
        val nextId = (players.maxOfOrNull { it.id } ?: 0) + 1
        return copy(players = players + Player(id = nextId, name = trimmed))
    }

    fun removePlayer(playerId: Int): Game {
        requirePlayer(playerId)
        return copy(players = players.filterNot { it.id == playerId })
    }

    fun adjustScore(playerId: Int, delta: Int): Game {
        requirePlayer(playerId)
        return copy(players = players.map { if (it.id == playerId) it.copy(score = it.score + delta) else it })
    }

    fun resetScores(): Game = copy(players = players.map { it.copy(score = 0) })

    private fun requirePlayer(playerId: Int) {
        require(players.any { it.id == playerId }) { "No player with id $playerId" }
    }
}
