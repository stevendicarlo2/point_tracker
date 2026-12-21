package com.stevendicarlo.pointtracker.presentation

import com.stevendicarlo.pointtracker.domain.PLAYER_COLOR_COUNT

/** An sRGB color, 0–255 per channel. Chosen to stay legible on both light and dark backgrounds. */
data class PlayerColor(val red: Int, val green: Int, val blue: Int) {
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
    }
}
