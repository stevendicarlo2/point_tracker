import Shared
import SwiftUI

extension PlayerColor {
    var swiftUIColor: Color {
        Color(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }
}

/// A small swatch of a player's color; outlined when the player has no color yet (a name typed during setup).
struct PlayerColorDot: View {
    let color: PlayerColor?

    var body: some View {
        Group {
            if let color {
                Circle().fill(color.swiftUIColor)
            } else {
                Circle().strokeBorder(.secondary, lineWidth: 1.5)
            }
        }
        .frame(width: 12, height: 12)
        .accessibilityHidden(true)
    }
}
