package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.domain.PLAYER_COLOR_COUNT
import com.stevendicarlo.pointtracker.domain.Player

/** An sRGB color, 0–255 per channel. Chosen to stay legible on both light and dark backgrounds. */
data class PlayerColor(val red: Int, val green: Int, val blue: Int) {
    init {
        require(listOf(red, green, blue).all { it in 0..255 }) { "Not an sRGB color: $red, $green, $blue" }
    }

    internal val rgb: Int get() = (red shl 16) or (green shl 8) or blue

    companion object {
        private val palette = listOf(
            PlayerColor(255, 69, 58), // red
            PlayerColor(10, 132, 255), // blue
            PlayerColor(48, 209, 88), // green
            PlayerColor(255, 159, 10), // orange
            PlayerColor(191, 90, 242), // purple
            PlayerColor(64, 200, 224), // teal
            PlayerColor(255, 55, 135), // pink
            PlayerColor(255, 214, 10), // yellow
            PlayerColor(94, 92, 230), // indigo
            PlayerColor(172, 142, 104), // brown
        ).also { check(it.size == PLAYER_COLOR_COUNT) }

        fun forIndex(colorIndex: Int): PlayerColor = palette[colorIndex]

        internal fun fromRgb(rgb: Int) = PlayerColor((rgb shr 16) and 0xFF, (rgb shr 8) and 0xFF, rgb and 0xFF)
    }
}

/** The color shown for a player: the one they picked, or else their assigned palette color. */
internal val Player.displayColor: PlayerColor
    get() = customColor?.let(PlayerColor::fromRgb) ?: PlayerColor.forIndex(colorIndex)
