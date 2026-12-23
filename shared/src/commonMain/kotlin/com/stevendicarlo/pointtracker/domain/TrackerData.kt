package com.stevendicarlo.pointtracker.domain

/** Result of an edit: the updated data plus the entity the edit created. */
data class Change<T>(val data: TrackerData, val result: T)

/** Everything the app tracks. Immutable; edits return new instances and reject invalid input by returning null. */
data class TrackerData(
    val games: List<Game> = emptyList(),
    val players: List<Player> = emptyList(),
    val matches: List<Match> = emptyList(),
    // An open screen or confirmation in another window can still refer to a deleted ID.
    internal val nextGameId: Long = nextId(games.map { it.id }),
    internal val nextMatchId: Long = nextId(matches.map { it.id }),
) {
    init {
        require(games.distinctBy { it.id }.size == games.size) { "Game ids must be unique" }
        require(players.distinctBy { it.id }.size == players.size) { "Player ids must be unique" }
        require(matches.distinctBy { it.id }.size == matches.size) { "Match ids must be unique" }
        require(nextGameId > 0 && games.all { it.id < nextGameId }) { "Invalid next game id" }
        require(nextMatchId > 0 && matches.all { it.id < nextMatchId }) { "Invalid next match id" }
        val gameIds = games.mapTo(mutableSetOf()) { it.id }
        val playerIds = players.mapTo(mutableSetOf()) { it.id }
        require(matches.all { it.gameId in gameIds && playerIds.containsAll(it.playerIds) }) {
            "Matches must reference known games and players"
        }
    }

    fun game(id: Long): Game? = games.find { it.id == id }

    fun player(id: Long): Player? = players.find { it.id == id }

    fun match(id: Long): Match? = matches.find { it.id == id }

    fun playerNamed(name: String): Player? = players.find { it.name.equals(name.trim(), ignoreCase = true) }

    /** How many matches, across all games, each player has been in. Players with none are absent. */
    fun matchCounts(): Map<Long, Int> = matches.flatMap { it.playerIds }.groupingBy { it }.eachCount()

    /** Players who have been in the most matches first, then alphabetically. Includes deleted players. */
    fun playersByMatchesPlayed(): List<Player> {
        val counts = matchCounts()
        return players.sortedWith(compareByDescending<Player> { counts[it.id] ?: 0 }.thenBy { it.name.lowercase() })
    }

    /** Sets a player's own color as 0xRRGGBB, or clears it with null. Returns null for an unknown player. */
    fun setPlayerColor(playerId: Long, customColor: Int?): TrackerData? =
        updatePlayer(playerId) { it.copy(customColor = customColor) }

    /**
     * Renames a player; their matches follow by id. Returns null for an unknown player, a blank name, or a name
     * another player (deleted or not) already uses, ignoring case.
     */
    fun renamePlayer(playerId: Long, name: String): TrackerData? {
        val normalized = normalizeName(name) ?: return null
        if (players.any { it.id != playerId && it.name.equals(normalized, ignoreCase = true) }) return null
        return updatePlayer(playerId) { it.copy(name = normalized) }
    }

    /** Hides a player from player pickers, or ([deleted] false) restores them. History is untouched. */
    fun setPlayerDeleted(playerId: Long, deleted: Boolean): TrackerData? =
        updatePlayer(playerId) { it.copy(isDeleted = deleted) }

    private fun updatePlayer(playerId: Long, transform: (Player) -> Player): TrackerData? {
        if (player(playerId) == null) return null
        return copy(players = players.map { if (it.id == playerId) transform(it) else it })
    }

    /**
     * Adds a player who hasn't played yet, with the least used color. Returns null for a blank name or one another
     * player (deleted or not) already uses, ignoring case.
     */
    fun addPlayer(name: String): Change<Player>? {
        val normalized = normalizeName(name) ?: return null
        if (playerNamed(normalized) != null) return null
        val player = Player(nextId(players.map { it.id }), normalized, leastUsedColor(players))
        return Change(copy(players = players + player), player)
    }

    /** Adds a game. Returns null when the name is blank or already used. */
    fun addGame(name: String): Change<Game>? {
        val normalized = normalizeName(name) ?: return null
        if (games.any { it.name.equals(normalized, ignoreCase = true) }) return null
        val game = Game(nextGameId, normalized)
        return Change(copy(games = games + game, nextGameId = nextGameId + 1), game)
    }

    /** Deletes a game and its matches, keeping all player profiles. Returns null for an unknown game. */
    fun deleteGame(gameId: Long): TrackerData? {
        if (game(gameId) == null) return null
        return copy(games = games.filterNot { it.id == gameId }, matches = matches.filterNot { it.gameId == gameId })
    }

    /** Deletes a single match in the specified game. Returns null if it isn't in that game. */
    fun deleteMatch(gameId: Long, matchId: Long): TrackerData? {
        if (match(matchId)?.gameId != gameId) return null
        return copy(matches = matches.filterNot { it.id == matchId })
    }

    /**
     * Starts a match with one empty round. Columns follow [choices]; [PlayerChoice.New] names that match an existing
     * player reuse that player. Returns null for an unknown game, no players, unknown or blank players, or duplicates.
     */
    fun startMatch(gameId: Long, choices: List<PlayerChoice>, nowEpochMillis: Long): Change<Match>? {
        if (game(gameId) == null || choices.isEmpty()) return null
        var allPlayers = players
        val columns = choices.map { choice ->
            val player = resolve(choice, allPlayers) ?: return null
            allPlayers = allPlayers.withActive(player)
            player.id
        }
        if (columns.toSet().size != columns.size) return null
        val match = Match(
            id = nextMatchId,
            gameId = gameId,
            createdAtEpochMillis = nowEpochMillis,
            playerIds = columns,
            rounds = listOf(Match.emptyRound(columns.size)),
        )
        return Change(copy(players = allPlayers, matches = matches + match, nextMatchId = nextMatchId + 1), match)
    }

    /**
     * Adds a player as a new last column of a match, with no scores in existing rounds. [PlayerChoice.New] names that
     * match an existing player reuse that player. Returns null for an unknown match, an unknown or blank player, or a
     * player already in the match.
     */
    fun addPlayerToMatch(matchId: Long, choice: PlayerChoice): Change<Match>? {
        val match = match(matchId) ?: return null
        val player = resolve(choice, players) ?: return null
        if (player.id in match.playerIds) return null
        val updated = match.withPlayerAdded(player.id)
        return Change(copy(players = players.withActive(player)).replaceMatch(updated), updated)
    }

    fun replaceMatch(match: Match): TrackerData {
        require(matches.any { it.id == match.id }) { "No match ${match.id}" }
        return copy(matches = matches.map { if (it.id == match.id) match else it })
    }
}

/** The existing player for [choice], or a new (unsaved) player for an unknown name. Null when invalid. */
private fun resolve(choice: PlayerChoice, players: List<Player>): Player? = when (choice) {
    is PlayerChoice.Existing -> players.find { it.id == choice.playerId }
    is PlayerChoice.New -> normalizeName(choice.name)?.takeIf { choice.hasValidColor }?.let { name ->
        players.find { it.name.equals(name, ignoreCase = true) }
            ?: Player(nextId(players.map { it.id }), name, choice.colorIndex ?: leastUsedColor(players), choice.customColor)
    }
}

private val PlayerChoice.New.hasValidColor: Boolean
    get() = (colorIndex == null || colorIndex in 0 until PLAYER_COLOR_COUNT) && (customColor == null || customColor in 0..0xFFFFFF)

/** Adds [player] if new; either way they end up not deleted, since they are playing again. */
private fun List<Player>.withActive(player: Player): List<Player> =
    if (any { it.id == player.id }) map { if (it.id == player.id) it.copy(isDeleted = false) else it } else this + player

private fun nextId(ids: List<Long>): Long = (ids.maxOrNull() ?: 0L) + 1
