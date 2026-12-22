package com.stevendicarlo.pointtracker.domain

/** A kind of game the user plays, such as "Hearts". */
data class Game(val id: Long, val name: String)

/** Number of distinct player colors. A player's [Player.colorIndex] picks one; presentation maps it to a real color. */
const val PLAYER_COLOR_COUNT = 10

/**
 * [colorIndex] is in `0 until PLAYER_COLOR_COUNT` and is the player's assigned color. [customColor], when set, is a
 * color the player picked instead, as 0xRRGGBB; it replaces the assigned color everywhere they appear.
 */
data class Player(val id: Long, val name: String, val colorIndex: Int, val customColor: Int? = null) {
    init {
        require(colorIndex in 0 until PLAYER_COLOR_COUNT) { "No player color $colorIndex" }
        require(customColor == null || customColor in 0..0xFFFFFF) { "Not an RGB color: $customColor" }
    }
}

/** The color used by the fewest [players], preferring the lowest index on ties, so colors spread out evenly. */
fun leastUsedColor(players: List<Player>): Int {
    val counts = IntArray(PLAYER_COLOR_COUNT)
    players.forEach { counts[it.colorIndex]++ }
    return counts.indices.minBy { counts[it] }
}

/**
 * One play-through of a [Game]. Columns follow [playerIds]; each round holds one optional score per column,
 * where `null` means the score has not been entered.
 */
data class Match(
    val id: Long,
    val gameId: Long,
    val createdAtEpochMillis: Long,
    val playerIds: List<Long>,
    val rounds: List<List<Int?>>,
) {
    init {
        require(playerIds.isNotEmpty()) { "A match needs at least one player" }
        require(playerIds.toSet().size == playerIds.size) { "Players in a match must be distinct" }
        require(rounds.all { it.size == playerIds.size }) { "Every round needs one entry per player" }
    }

    val totals: List<Int>
        get() = playerIds.indices.map { column -> rounds.sumOf { it[column] ?: 0 } }

    /**
     * Columns ordered from highest to lowest total; tied columns keep their column order. Each is paired with its
     * rank, where tied totals share a rank (1, 1, 3).
     */
    val standings: List<Pair<Int, Int>>
        get() {
            val totals = totals
            val order = playerIds.indices.sortedByDescending { totals[it] }
            return order.map { column -> column to 1 + totals.count { it > totals[column] } }
        }

    /** Columns of the players with the highest total, or empty when every player is tied. */
    val leaderColumns: Set<Int>
        get() {
            val totals = totals
            val top = totals.max()
            if (totals.all { it == top }) return emptySet()
            return totals.indices.filterTo(mutableSetOf()) { totals[it] == top }
        }

    /** Rounds with at least one entered score. */
    val playedRoundCount: Int
        get() = rounds.count { round -> round.any { it != null } }

    fun withScore(round: Int, column: Int, points: Int?): Match {
        require(round in rounds.indices) { "No round $round" }
        require(column in playerIds.indices) { "No column $column" }
        return copy(
            rounds = rounds.mapIndexed { r, scores ->
                if (r == round) scores.mapIndexed { c, score -> if (c == column) points else score } else scores
            },
        )
    }

    fun withNewRound(): Match = copy(rounds = rounds + listOf(emptyRound(playerIds.size)))

    /** Moves the column at [from] so it ends up at index [to]; its scores move with it. */
    fun withPlayerMoved(from: Int, to: Int): Match {
        require(from in playerIds.indices) { "No column $from" }
        require(to in playerIds.indices) { "No column $to" }
        if (from == to) return this
        return copy(playerIds = playerIds.moved(from, to), rounds = rounds.map { it.moved(from, to) })
    }

    /** Adds a column for [playerId] at the end, with no score in any existing round. */
    fun withPlayerAdded(playerId: Long): Match {
        require(playerId !in playerIds) { "Player $playerId is already in the match" }
        return copy(playerIds = playerIds + playerId, rounds = rounds.map { it + null })
    }

    companion object {
        fun emptyRound(playerCount: Int): List<Int?> = List(playerCount) { null }
    }
}

/** Returns a copy with the element at [from] moved to index [to]. */
fun <T> List<T>.moved(from: Int, to: Int): List<T> = toMutableList().apply { add(to, removeAt(from)) }

/** How a player is chosen for a new match: someone who has played before, or a new name. */
sealed interface PlayerChoice {
    data class Existing(val playerId: Long) : PlayerChoice
    data class New(val name: String) : PlayerChoice
}

/** Returns the trimmed name, or null when it is blank. Names are compared case-insensitively. */
fun normalizeName(raw: String): String? = raw.trim().takeIf { it.isNotEmpty() }
