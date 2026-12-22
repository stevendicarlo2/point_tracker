import Shared
import SwiftUI

extension PlayerColor {
    var swiftUIColor: Color {
        Color(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }

    /// The sRGB color closest to `color`; colors outside sRGB (such as Display P3 picks) are clamped.
    convenience init?(_ color: Color) {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        guard UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return nil }
        func channel(_ value: CGFloat) -> Int32 { Int32((min(max(value, 0), 1) * 255).rounded()) }
        self.init(red: channel(red), green: channel(green), blue: channel(blue))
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
