package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.domain.TrackerData
import com.stevendicarlo.pointtracker.domain.normalizeName

/**
 * A name typed for someone new that, ignoring case, is already a saved player's (deleted or not). Names stay unique,
 * so the user resolves it: use the existing player when [option] allows, give the new player another name, or rename
 * the existing player and give the new one [typedName].
 */
data class NameConflict(val typedName: String, val existing: ExistingPlayer, val option: ExistingPlayerOption)

data class ExistingPlayer(
    val id: Long,
    val name: String,
    val color: PlayerColor,
    val matchCount: Int,
    val isDeleted: Boolean,
)

enum class ExistingPlayerOption {
    /** Add the existing player instead. */
    ADD,

    /** Restore the deleted player, and add them where players are being picked. */
    RESTORE,

    /** Already in this match (or selected for it), so only renaming resolves the conflict. */
    ALREADY_PLAYING,

    /** Already listed on the Players tab, so only renaming resolves the conflict. */
    ALREADY_LISTED,
}

enum class NameProblem { BLANK, TAKEN }

/** Resolves a [NameConflict] on a screen where players are named. Shared so every frontend offers the same choices. */
interface NameConflictResolver {
    /** The conflict typing [name] for someone new would cause, or null when the name is free or blank. */
    fun nameConflict(name: String): NameConflict?

    /** Why [name] can't be given to a player, or null when it's free. */
    fun problemWithNewName(name: String): NameProblem?

    /** Uses the existing player as [NameConflict.option] describes. False when it no longer applies. */
    fun useExistingPlayer(conflict: NameConflict): Boolean

    /** Adds the new player under [newName] instead. False when [newName] isn't free. */
    fun addUnderNewName(conflict: NameConflict, newName: String): Boolean

    /**
     * Renames the existing player to [newName] everywhere, then adds the new player as [NameConflict.typedName].
     * False when [newName] isn't free or the existing player changed.
     */
    fun renameExistingPlayer(conflict: NameConflict, newName: String): Boolean
}

/** The conflict for [name], given which players are already [playing] and whether an active player can be added. */
internal fun TrackerData.nameConflict(name: String, playing: Collection<Long>, canAddActive: Boolean): NameConflict? {
    val typed = normalizeName(name) ?: return null
    val player = playerNamed(typed) ?: return null
    val option = when {
        player.id in playing -> ExistingPlayerOption.ALREADY_PLAYING
        player.isDeleted -> ExistingPlayerOption.RESTORE
        canAddActive -> ExistingPlayerOption.ADD
        else -> ExistingPlayerOption.ALREADY_LISTED
    }
    val existing = ExistingPlayer(player.id, player.name, player.displayColor, matchCounts()[player.id] ?: 0, player.isDeleted)
    return NameConflict(typed, existing, option)
}

/** Whether [conflict] still describes this data, so acting on it can't affect someone else. */
internal fun TrackerData.isCurrent(conflict: NameConflict, playing: Collection<Long>, canAddActive: Boolean): Boolean =
    nameConflict(conflict.typedName, playing, canAddActive) == conflict

/** Saved players' names are taken, as are any [alsoTaken] (names typed but not saved yet). */
internal fun TrackerData.newNameProblem(name: String, alsoTaken: Collection<String> = emptyList()): NameProblem? {
    val normalized = normalizeName(name) ?: return NameProblem.BLANK
    val taken = playerNamed(normalized) != null || alsoTaken.any { it.equals(normalized, ignoreCase = true) }
    return if (taken) NameProblem.TAKEN else null
}
