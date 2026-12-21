import Shared
import SwiftUI

/// Landscape scoreboard for everyone at the table: each player's total, largest first, as big as the screen allows.
struct ScoreboardDisplay: View {
    let standings: [Standing]

    var body: some View {
        GeometryReader { geometry in
            let rowHeight = geometry.size.height / CGFloat(max(standings.count, 1))
            let scoreSize = min(rowHeight * 0.75, 200)
            VStack(spacing: 0) {
                ForEach(standings, id: \.player.id) { standing in
                    row(standing, scoreSize: scoreSize)
                        .frame(height: rowHeight)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
        .animation(.snappy, value: standings.map(\.player.id))
    }

    private func row(_ standing: Standing, scoreSize: CGFloat) -> some View {
        HStack(spacing: scoreSize * 0.2) {
            Text("\(standing.rank)")
                .font(.system(size: scoreSize * 0.4, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(minWidth: scoreSize * 0.5, alignment: .trailing)
            Capsule()
                .fill(standing.player.color.swiftUIColor)
                .frame(width: max(6, scoreSize * 0.07), height: scoreSize * 0.8)
            Text(standing.player.name)
                .font(.system(size: scoreSize * 0.5, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
            Spacer(minLength: 16)
            if standing.isLeader {
                Image(systemName: "crown.fill")
                    .font(.system(size: scoreSize * 0.4))
                    .foregroundStyle(.yellow)
            }
            Text("\(standing.points)")
                .font(.system(size: scoreSize, weight: .bold, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(standing.rank). \(standing.player.name), \(standing.points) points\(standing.isLeader ? ", leading" : "")")
        .accessibilityIdentifier("standing-\(standing.player.name)")
    }
}
