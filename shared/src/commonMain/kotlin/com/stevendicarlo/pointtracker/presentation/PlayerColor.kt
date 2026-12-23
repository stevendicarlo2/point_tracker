package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.domain.PLAYER_COLOR_COUNT
import com.stevendicarlo.pointtracker.domain.Player

/** An sRGB color, 0–255 per channel. */
data class PlayerColor(val red: Int, val green: Int, val blue: Int) {
    init {
        require(listOf(red, green, blue).all { it in 0..255 }) { "Not an sRGB color: $red, $green, $blue" }
    }

    internal val rgb: Int get() = (red shl 16) or (green shl 8) or blue

    companion object {
        // Players store palette indices. Keep the original ten entries at their existing indices.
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
            PlayerColor(232, 94, 48),
            PlayerColor(186, 232, 48),
            PlayerColor(218, 20, 57), // cherry red
            PlayerColor(48, 232, 171),
            PlayerColor(245, 217, 152), // butter yellow
            PlayerColor(104, 119, 130), // slate gray
            PlayerColor(125, 48, 232),
            PlayerColor(232, 48, 232),
            PlayerColor(200, 100, 180), // dusty orchid
            PlayerColor(232, 186, 48),
            PlayerColor(173, 31, 31),
            PlayerColor(173, 102, 31),
            PlayerColor(173, 162, 31),
            PlayerColor(31, 173, 31),
            PlayerColor(31, 173, 162),
            PlayerColor(31, 114, 173),
            PlayerColor(31, 42, 173),
            PlayerColor(114, 31, 173),
            PlayerColor(173, 31, 150),
            PlayerColor(173, 31, 66),
            PlayerColor(236, 140, 121),
            PlayerColor(139, 112, 85), // walnut brown
            PlayerColor(179, 236, 121),
            PlayerColor(255, 175, 129), // peach
            PlayerColor(121, 236, 236),
            PlayerColor(245, 165, 166), // pale red
            PlayerColor(140, 121, 236),
            PlayerColor(142, 130, 189), // muted lavender
            PlayerColor(236, 121, 198),
            PlayerColor(236, 236, 121),
            PlayerColor(186, 125, 94),
            PlayerColor(186, 171, 94),
            PlayerColor(125, 186, 94),
            PlayerColor(138, 138, 138), // neutral gray
            PlayerColor(162, 128, 10), // golden ochre
            PlayerColor(203, 73, 11), // burnt orange
            PlayerColor(125, 94, 186),
            PlayerColor(98, 132, 39), // olive green
            PlayerColor(186, 94, 125),
            PlayerColor(186, 94, 94),
        ).also { check(it.size == PLAYER_COLOR_COUNT) }

        fun forIndex(colorIndex: Int): PlayerColor = palette[colorIndex]

        internal fun fromRgb(rgb: Int) = PlayerColor((rgb shr 16) and 0xFF, (rgb shr 8) and 0xFF, rgb and 0xFF)
    }
}

/** The color shown for a player: the one they picked, or else their assigned palette color. */
internal val Player.displayColor: PlayerColor
    get() = customColor?.let(PlayerColor::fromRgb) ?: PlayerColor.forIndex(colorIndex)
