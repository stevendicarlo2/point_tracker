import Shared
import SwiftUI

/// Landscape scoreboard for everyone at the table: a tile per player, in reading order from highest total to lowest,
/// wrapped into as many rows as makes the tiles largest. A dial in the corner limits it to the first few rounds; tiles
/// are laid out around it.
struct ScoreboardDisplay: View {
    /// Standings over every round.
    let standings: [Standing]
    let roundCount: Int
    /// How many rounds to count; nil (the default) counts every round.
    @Binding var throughRound: Int?
    /// Standings over only the first n rounds.
    let standingsThrough: (Int) -> [Standing]

    private let spacing: CGFloat = 12

    private var hasDial: Bool { roundCount > 1 }

    var body: some View {
        let standings = shownStandings
        GeometryReader { geometry in
            let dialRadius = hasDial ? min(120, geometry.size.height * 0.33) : 0
            let area = geometry.size.insetBy(spacing)
            // The dial is centred on the corner just outside the padded area.
            let layout = TileLayout(
                count: standings.count,
                in: area,
                avoiding: hasDial ? Disc(center: CGPoint(x: area.width + spacing, y: area.height + spacing), radius: dialRadius + spacing) : nil,
                spacing: spacing
            )
            ZStack(alignment: .topLeading) {
                ForEach(Array(standings.enumerated()), id: \.element.player.id) { index, standing in
                    // Keyed by player and positioned explicitly, so a tile slides to its new place when the order changes.
                    tile(standing, size: layout.tileSize)
                        .frame(width: layout.tileSize.width, height: layout.tileSize.height)
                        // Rendered as one image, so text whose value changes slides with its tile instead of
                        // fading out where the tile was and back in where it lands.
                        .drawingGroup()
                        .offset(layout.origin(of: index))
                }
            }
            .padding(spacing)
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
            .overlay(alignment: .bottomTrailing) {
                if hasDial {
                    RoundDial(labels: dialLabels, selection: selectionBinding, radius: dialRadius)
                }
            }
            // The dial's labels settle with the same motion as the tiles re-sorting.
            .animation(.snappy, value: standings.map(\.player.id))
        }
        // The dial sits in the corner, where iOS otherwise holds touches back while checking for its own edge swipes.
        .defersSystemGestures(on: [.bottom, .trailing])
    }

    private var dialLabels: [String] {
        (1..<max(roundCount, 1)).map(String.init) + ["Total"]
    }

    /// The dial's labels are rounds 1 to n-1, then Total (every round) last.
    private var selectionBinding: Binding<Int> {
        let last = dialLabels.count - 1
        return Binding(
            get: { throughRound.map { min($0, roundCount) - 1 }.map { min($0, last) } ?? last },
            set: { throughRound = $0 == last ? nil : $0 + 1 }
        )
    }

    private var shownStandings: [Standing] {
        let index = selectionBinding.wrappedValue
        guard index < dialLabels.count - 1 else { return standings }
        return standingsThrough(index + 1)
    }

    private func tile(_ standing: Standing, size: CGSize) -> some View {
        let color = standing.player.color.swiftUIColor
        let scoreSize = min(size.height * 0.5, size.width * 0.4)
        let labelSize = max(scoreSize * 0.32, 14)
        return VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                // The latest round this player has scored in; a blank round means they didn't play it.
                Text(standing.latestRound > 0 ? "\(standing.latestRound)" : "–")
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
        .accessibilityLabel(
            "\(standing.player.name), \(standing.points) points, "
                + (standing.latestRound > 0 ? "last played round \(standing.latestRound)" : "no rounds played")
                + (standing.isLeader ? ", leading" : "")
        )
        .accessibilityIdentifier("standing-\(standing.player.name)")
    }
}

/// A circle tiles must keep clear of.
private struct Disc {
    let center: CGPoint
    let radius: CGFloat

    func intersects(_ rect: CGRect) -> Bool {
        let dx = max(rect.minX - center.x, 0, center.x - rect.maxX)
        let dy = max(rect.minY - center.y, 0, center.y - rect.maxY)
        return dx * dx + dy * dy < radius * radius
    }
}

/// Places equal tiles left to right, top to bottom, choosing the arrangement that makes them largest while keeping
/// clear of an optional disc in the bottom-right corner. Candidates: every column count, with a short last row
/// centred or left-aligned (leaving the corner free), in the whole area or with a strip beside or above the disc left
/// empty.
private struct TileLayout {
    let tileSize: CGSize
    private let origins: [CGSize]

    /// Tiles wider than this (width to height) look stretched, so extra width counts for nothing.
    private static let maxAspect: CGFloat = 1.6

    init(count: Int, in size: CGSize, avoiding disc: Disc?, spacing: CGFloat) {
        var regions = [size]
        if let disc {
            regions.append(CGSize(width: disc.center.x - disc.radius, height: size.height))
            regions.append(CGSize(width: size.width, height: disc.center.y - disc.radius))
        }
        var best: (size: CGSize, origins: [CGSize], score: CGFloat) = (.zero, [], -.infinity)
        for region in regions where region.width > 0 && region.height > 0 {
            for columns in 1...max(count, 1) {
                for centresLastRow in [true, false] {
                    let rows = (max(count, 1) + columns - 1) / columns
                    let tile = CGSize(
                        width: (region.width - spacing * CGFloat(columns - 1)) / CGFloat(columns),
                        height: (region.height - spacing * CGFloat(rows - 1)) / CGFloat(rows)
                    )
                    guard tile.width > 0, tile.height > 0 else { continue }
                    let origins = (0..<count).map {
                        Self.origin(of: $0, count: count, columns: columns, tile: tile, spacing: spacing, centresLastRow: centresLastRow)
                    }
                    if let disc, origins.contains(where: { disc.intersects(CGRect(origin: CGPoint(x: $0.width, y: $0.height), size: tile)) }) {
                        continue
                    }
                    // How big the contents can be: limited by height, or by width once narrower than maxAspect.
                    // Ties prefer the earlier candidate: whole area, centred last row.
                    let score = min(tile.height, tile.width / Self.maxAspect)
                    if score > best.score + 0.5 { best = (tile, origins, score) }
                }
            }
        }
        tileSize = best.size
        origins = best.origins
    }

    func origin(of index: Int) -> CGSize {
        origins.indices.contains(index) ? origins[index] : .zero
    }

    private static func origin(of index: Int, count: Int, columns: Int, tile: CGSize, spacing: CGFloat, centresLastRow: Bool) -> CGSize {
        let row = index / columns
        let column = index % columns
        let inRow = min(columns, count - row * columns)
        let indent = centresLastRow ? CGFloat(columns - inRow) * (tile.width + spacing) / 2 : 0
        return CGSize(
            width: indent + CGFloat(column) * (tile.width + spacing),
            height: CGFloat(row) * (tile.height + spacing)
        )
    }
}

private extension CGSize {
    func insetBy(_ inset: CGFloat) -> CGSize {
        CGSize(width: max(width - 2 * inset, 0), height: max(height - 2 * inset, 0))
    }
}
