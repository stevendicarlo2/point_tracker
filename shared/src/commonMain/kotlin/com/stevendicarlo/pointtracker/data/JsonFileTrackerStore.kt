package com.stevendicarlo.pointtracker.data

import com.stevendicarlo.pointtracker.domain.Game
import com.stevendicarlo.pointtracker.domain.Match
import com.stevendicarlo.pointtracker.domain.Player
import com.stevendicarlo.pointtracker.domain.TrackerData
import com.stevendicarlo.pointtracker.domain.leastUsedColor
import kotlinx.io.IOException
import kotlinx.io.buffered
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlinx.io.readString
import kotlinx.io.writeString
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/** Stores all data in a single JSON file, replaced atomically on every save. */
class JsonFileTrackerStore(private val file: Path) : TrackerStore {

    override fun load(): TrackerData? {
        if (!SystemFileSystem.exists(file)) return null
        val text = try {
            SystemFileSystem.source(file).buffered().use { it.readString() }
        } catch (e: IOException) {
            throw TrackerStoreException("Could not read $file", e)
        }
        return try {
            json.decodeFromString<StoredData>(text).toDomain()
        } catch (e: IllegalArgumentException) {
            // Covers both malformed JSON (SerializationException) and data that breaks domain invariants.
            throw TrackerStoreException("Could not parse $file", e)
        }
    }

    override fun save(data: TrackerData) {
        val directory = file.parent ?: throw TrackerStoreException("$file has no parent directory")
        val temp = Path(directory, "${file.name}.tmp")
        try {
            SystemFileSystem.createDirectories(directory)
            SystemFileSystem.sink(temp).buffered().use { it.writeString(json.encodeToString(StoredData.from(data))) }
            SystemFileSystem.atomicMove(temp, file)
        } catch (e: IOException) {
            throw TrackerStoreException("Could not write $file", e)
        }
    }

    private companion object {
        val json = Json { prettyPrint = true }
    }
}

private const val CURRENT_VERSION = 1

@Serializable
private data class StoredData(
    val version: Int,
    val games: List<StoredGame>,
    val players: List<StoredPlayer>,
    val matches: List<StoredMatch>,
    val nextGameId: Long? = null,
    val nextMatchId: Long? = null,
) {
    fun toDomain(): TrackerData {
        require(version == CURRENT_VERSION) { "Unsupported data version $version" }
        return TrackerData(
            games = games.map { Game(it.id, it.name) },
            players = players.sortedBy { it.id }.fold(emptyList<Player>()) { loaded, stored ->
                // Players saved before colors existed have none; give them one the same way new players get one.
                loaded + Player(
                    stored.id,
                    stored.name,
                    stored.colorIndex ?: leastUsedColor(loaded),
                    stored.customColor,
                    stored.isDeleted,
                )
            },
            matches = matches.map { Match(it.id, it.gameId, it.createdAtEpochMillis, it.playerIds, it.rounds) },
            nextGameId = nextGameId ?: ((games.maxOfOrNull { it.id } ?: 0) + 1),
            nextMatchId = nextMatchId ?: ((matches.maxOfOrNull { it.id } ?: 0) + 1),
        )
    }

    companion object {
        fun from(data: TrackerData) = StoredData(
            version = CURRENT_VERSION,
            games = data.games.map { StoredGame(it.id, it.name) },
            players = data.players.map { StoredPlayer(it.id, it.name, it.colorIndex, it.customColor, it.isDeleted) },
            matches = data.matches.map { StoredMatch(it.id, it.gameId, it.createdAtEpochMillis, it.playerIds, it.rounds) },
            nextGameId = data.nextGameId,
            nextMatchId = data.nextMatchId,
        )
    }
}

@Serializable
private data class StoredGame(val id: Long, val name: String)

@Serializable
private data class StoredPlayer(
    val id: Long,
    val name: String,
    val colorIndex: Int? = null,
    val customColor: Int? = null,
    val isDeleted: Boolean = false,
)

@Serializable
private data class StoredMatch(
    val id: Long,
    val gameId: Long,
    val createdAtEpochMillis: Long,
    val playerIds: List<Long>,
    val rounds: List<List<Int?>>,
)
