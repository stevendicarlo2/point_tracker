package com.stevendicarlo.pointtracker.domain

/** A kind of game the user plays, such as "Hearts". */
data class Game(val id: Long, val name: String)

/** Number of distinct player colors. A player's [Player.colorIndex] picks one; presentation maps it to a real color. */
const val PLAYER_COLOR_COUNT = 50

/**
 * Players are identified by [id]; matches refer to them by id, so renaming keeps their history.
 * [colorIndex] is in `0 until PLAYER_COLOR_COUNT` and is the player's assigned color. [customColor], when set, is a
 * color the player picked instead, as 0xRRGGBB; it replaces the assigned color everywhere they appear.
 * A [isDeleted] player keeps their history but is no longer offered when picking players.
 */
data class Player(
    val id: Long,
    val name: String,
    val colorIndex: Int,
    val customColor: Int? = null,
    val isDeleted: Boolean = false,
) {
    init {
        require(colorIndex in 0 until PLAYER_COLOR_COUNT) { "No player color $colorIndex" }
        require(customColor == null || customColor in 0..0xFFFFFF) { "Not an RGB color: $customColor" }
    }
}

/** The color used by the fewest [players], preferring the lowest index on ties, so colors spread out evenly. */
fun leastUsedColor(players: List<Player>): Int = leastUsedColorAmong(players.map { it.colorIndex })

/** The least used of [colorIndices], as for [leastUsedColor]. */
fun leastUsedColorAmong(colorIndices: List<Int>): Int {
    val counts = IntArray(PLAYER_COLOR_COUNT)
    colorIndices.forEach { counts[it]++ }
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
        get() = totalsThrough(rounds.size)

    /** Each column's total over the first [roundCount] rounds; an unscored round adds nothing. */
    fun totalsThrough(roundCount: Int): List<Int> =
        playerIds.indices.map { column -> rounds.take(roundCount).sumOf { it[column] ?: 0 } }

    /**
     * For each column, the number (1-based) of the latest of the first [roundCount] rounds the player has a score in,
     * including 0; 0 when they have none. A blank entry means the player didn't play that round.
     */
    fun latestRoundPlayedThrough(roundCount: Int): List<Int> =
        playerIds.indices.map { column -> rounds.take(roundCount).indexOfLast { it[column] != null } + 1 }

    /** Columns ordered from highest to lowest total over the first [roundCount] rounds; ties keep column order. */
    fun standingsThrough(roundCount: Int): List<Int> {
        val totals = totalsThrough(roundCount)
        return playerIds.indices.sortedByDescending { totals[it] }
    }

    val leaderColumns: Set<Int>
        get() = leaderColumnsThrough(rounds.size)

    /** Columns with the highest total over the first [roundCount] rounds, or empty when every player is tied. */
    fun leaderColumnsThrough(roundCount: Int): Set<Int> {
        val totals = totalsThrough(roundCount)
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

    /** Whether [round] can be removed: it has no scores, not even 0. */
    fun canRemoveRound(round: Int): Boolean =
        round in rounds.indices && rounds[round].all { it == null }

    /** Removes an empty round; later rounds move up a number. */
    fun withRoundRemoved(round: Int): Match {
        require(canRemoveRound(round)) { "Round $round can't be removed" }
        return copy(rounds = rounds.filterIndexed { index, _ -> index != round })
    }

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

    /** Whether [playerId] can leave: they are playing, and someone else would remain. */
    fun canRemovePlayer(playerId: Long): Boolean = playerId in playerIds && playerIds.size > 1

    /** Removes [playerId]'s column and every score in it. Rounds stay, even if now empty. */
    fun withPlayerRemoved(playerId: Long): Match {
        require(canRemovePlayer(playerId)) { "Player $playerId can't be removed" }
        val column = playerIds.indexOf(playerId)
        return copy(
            playerIds = playerIds.filterIndexed { index, _ -> index != column },
            rounds = rounds.map { round -> round.filterIndexed { index, _ -> index != column } },
        )
    }

    companion object {
        fun emptyRound(playerCount: Int): List<Int?> = List(playerCount) { null }
    }
}

/** Returns a copy with the element at [from] moved to index [to]. */
fun <T> List<T>.moved(from: Int, to: Int): List<T> = toMutableList().apply { add(to, removeAt(from)) }

/**
 * How a player is chosen for a new match: someone who has played before, or a new name. A new player is saved with
 * [New.colorIndex] when given (otherwise the least used color) and [New.customColor] as their own color.
 */
sealed interface PlayerChoice {
    data class Existing(val playerId: Long) : PlayerChoice
    data class New(val name: String, val colorIndex: Int? = null, val customColor: Int? = null) : PlayerChoice
}

/** Returns the trimmed name, or null when it is blank. Names are compared case-insensitively. */
fun normalizeName(raw: String): String? = raw.trim().takeIf { it.isNotEmpty() }
