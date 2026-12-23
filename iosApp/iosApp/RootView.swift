import Shared
import SwiftUI

enum Route: Hashable {
    case game(Int64)
    case match(Int64)
}

struct RootView: View {
    let repository: TrackerRepository
    @State private var path: [Route] = []
    @State private var storageProblem: StorageProblem?

    var body: some View {
        TabView {
            Tab("Games", systemImage: "dice") {
                NavigationStack(path: $path) {
                    GamesView(repository: repository) { path.append(.game($0)) }
                        .navigationDestination(for: Route.self) { route in
                            switch route {
                            case .game(let gameId):
                                MatchesView(repository: repository, gameId: gameId) { path.append(.match($0)) }
                            case .match(let matchId):
                                MatchView(repository: repository, matchId: matchId) { newMatchId in
                                    path = Array(path.dropLast()) + [.match(newMatchId)]
                                }
                                .id(matchId)
                            }
                        }
                }
                .toolbar(isShowingMatch ? .hidden : .visible, for: .tabBar)
            }
            Tab("Players", systemImage: "person.2") {
                NavigationStack {
                    PlayersView(repository: repository)
                }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if let storageProblem {
                Text(message(for: storageProblem))
                    .font(.footnote)
                    .frame(maxWidth: .infinity)
                    .padding(8)
                    .background(.red.opacity(0.15))
            }
        }
        .task {
            for await problem in repository.storageProblem {
                storageProblem = problem
            }
        }
    }

    private var isShowingMatch: Bool {
        if case .match = path.last { return true }
        return false
    }

    private func message(for problem: StorageProblem) -> String {
        switch problem {
        case .loadFailed: "Saved data couldn't be read. Changes won't be saved."
        case .saveFailed: "Changes couldn't be saved."
        }
    }
}
