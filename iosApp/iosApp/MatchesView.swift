import Shared
import SwiftUI

struct MatchesView: View {
    private let repository: TrackerRepository
    private let gameId: Int64
    private let onStartMatch: (Int64) -> Void
    private let viewModel: MatchesViewModel
    @State private var state: MatchesState
    @State private var isCreatingMatch = false

    init(repository: TrackerRepository, gameId: Int64, onStartMatch: @escaping (Int64) -> Void) {
        self.repository = repository
        self.gameId = gameId
        self.onStartMatch = onStartMatch
        let viewModel = MatchesViewModel(repository: repository, gameId: gameId)
        self.viewModel = viewModel
        _state = State(initialValue: viewModel.currentState)
    }

    var body: some View {
        List(state.matches, id: \.id) { match in
            NavigationLink(value: Route.match(match.id)) {
                MatchRow(match: match)
            }
        }
        .overlay {
            if state.matches.isEmpty {
                ContentUnavailableView(
                    "No Matches",
                    systemImage: "list.number",
                    description: Text("Start a new match to begin keeping score.")
                )
            }
        }
        .navigationTitle(state.gameName)
        .toolbar {
            Button("New Match", systemImage: "plus") { isCreatingMatch = true }
        }
        .sheet(isPresented: $isCreatingMatch) {
            NewMatchView(repository: repository, gameId: gameId) { matchId in
                isCreatingMatch = false
                onStartMatch(matchId)
            }
            .interactiveDismissDisabled()
        }
        .task {
            for await newState in viewModel.state {
                state = newState
            }
        }
    }
}

private struct MatchRow: View {
    let match: MatchSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(Self.shortDate(Date(timeIntervalSince1970: Double(match.createdAtEpochMillis) / 1000)))
            HStack(spacing: 10) {
                ColoredNames(players: match.listedPlayers)
                if match.morePlayerCount > 0 {
                    Text("+\(match.morePlayerCount) more")
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
            }
            .font(.subheadline)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(playersLabel)
            HStack(spacing: 6) {
                if match.leaders.isEmpty {
                    Text("^[\(Int(match.roundCount)) round](inflect: true)")
                } else {
                    Text("^[\(Int(match.roundCount)) round](inflect: true) · Leading:")
                        .fixedSize()
                    HStack(spacing: 10) { ColoredNames(players: match.leaders) }
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(detailLabel)
        }
    }

    /// Numeric date with a two-digit year, then the time: "12/21/26 1:57 PM" in the US, in the locale's own order.
    private static func shortDate(_ date: Date) -> String {
        let day = date.formatted(.dateTime.month(.defaultDigits).day().year(.twoDigits))
        // The system puts a narrow no-break space before AM/PM, which reads as "1:57PM" at this size.
        let time = date.formatted(date: .omitted, time: .shortened).replacingOccurrences(of: "\u{202F}", with: " ")
        return "\(day) \(time)"
    }

    private var playersLabel: String {
        let names = match.listedPlayers.map(\.name).joined(separator: ", ")
        return match.morePlayerCount > 0 ? "\(names), and \(match.morePlayerCount) more" : names
    }

    private var detailLabel: String {
        let rounds = String(AttributedString(localized: "^[\(Int(match.roundCount)) round](inflect: true)").characters)
        guard !match.leaders.isEmpty else { return rounds }
        return "\(rounds), leading: \(match.leaders.map(\.name).joined(separator: ", "))"
    }
}

/// Player names, each after a dot in the player's color.
private struct ColoredNames: View {
    let players: [MatchPlayer]

    var body: some View {
        ForEach(players, id: \.id) { player in
            HStack(spacing: 4) {
                PlayerColorDot(color: player.color)
                Text(player.name)
                    .lineLimit(1)
            }
        }
    }
}
