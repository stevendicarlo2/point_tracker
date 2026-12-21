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
            Text(Date(timeIntervalSince1970: Double(match.createdAtEpochMillis) / 1000), format: .dateTime.month().day().year().hour().minute())
            Text(match.playerNames)
                .font(.subheadline)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var detail: AttributedString {
        var text = AttributedString(localized: "^[\(Int(match.roundCount)) round](inflect: true)")
        if !match.leaderNames.isEmpty {
            text += AttributedString(" · Leading: \(match.leaderNames)")
        }
        return text
    }
}
