import Shared
import SwiftUI

/// Landscape scoreboard for everyone at the table: a tile per player, in reading order from highest total to lowest,
/// wrapped into as many rows as makes the tiles largest.
struct ScoreboardDisplay: View {
    let standings: [Standing]

    private let spacing: CGFloat = 12

    var body: some View {
        GeometryReader { geometry in
            let layout = TileLayout(count: standings.count, in: geometry.size, spacing: spacing)
            ZStack(alignment: .topLeading) {
                ForEach(Array(standings.enumerated()), id: \.element.player.id) { index, standing in
                    // Keyed by player and positioned explicitly, so a tile slides to its new place when the order changes.
                    tile(standing, size: layout.tileSize)
                        .frame(width: layout.tileSize.width, height: layout.tileSize.height)
                        .offset(layout.origin(of: index))
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
        }
        .padding(spacing)
        .animation(.snappy, value: standings.map(\.player.id))
    }

    private func tile(_ standing: Standing, size: CGSize) -> some View {
        let color = standing.player.color.swiftUIColor
        let scoreSize = min(size.height * 0.5, size.width * 0.4)
        let labelSize = max(scoreSize * 0.32, 14)
        return VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(standing.rank)")
                    .foregroundStyle(.secondary)
                Spacer()
                if standing.isLeader {
                    Image(systemName: "crown.fill")
                        .foregroundStyle(.yellow)
                }
            }
            .font(.system(size: labelSize, weight: .semibold, design: .rounded))
            Spacer(minLength: 0)
            Text("\(standing.points)")
                .font(.system(size: scoreSize, weight: .bold, design: .rounded).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.3)
            Spacer(minLength: 0)
            Text(standing.player.name)
                .font(.system(size: labelSize, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .padding(labelSize * 0.6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(color.opacity(0.22), in: .rect(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(color, lineWidth: standing.isLeader ? 5 : 3))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(standing.rank). \(standing.player.name), \(standing.points) points\(standing.isLeader ? ", leading" : "")")
        .accessibilityIdentifier("standing-\(standing.player.name)")
    }
}

/// Places equal tiles left to right, top to bottom, choosing the column count that makes them largest.
/// A short last row is centred.
private struct TileLayout {
    let count: Int
    let columns: Int
    let tileSize: CGSize
    let spacing: CGFloat

    /// Tiles wider than this (width to height) look stretched, so extra width counts for nothing.
    private static let maxAspect: CGFloat = 1.6

    init(count: Int, in size: CGSize, spacing: CGFloat) {
        self.count = count
        self.spacing = spacing
        var best = (columns: 1, size: CGSize.zero, score: -CGFloat.infinity)
        for columns in 1...max(count, 1) {
            let rows = (max(count, 1) + columns - 1) / columns
            let width = (size.width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
            let height = (size.height - spacing * CGFloat(rows - 1)) / CGFloat(rows)
            // How big the contents can be: limited by height, or by width once the tile is narrower than maxAspect.
            let score = min(height, width / Self.maxAspect)
            if score > best.score {
                best = (columns, CGSize(width: max(width, 0), height: max(height, 0)), score)
            }
        }
        columns = best.columns
        tileSize = best.size
    }

    func origin(of index: Int) -> CGSize {
        let row = index / columns
        let column = index % columns
        let inRow = min(columns, count - row * columns)
        let indent = CGFloat(columns - inRow) * (tileSize.width + spacing) / 2
        return CGSize(
            width: indent + CGFloat(column) * (tileSize.width + spacing),
            height: CGFloat(row) * (tileSize.height + spacing)
        )
    }
}
