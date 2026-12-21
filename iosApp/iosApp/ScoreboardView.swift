import Shared
import SwiftUI

struct ScoreboardView: View {
    @State private var model = ScoreboardModel()
    @State private var newPlayerName = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(model.state.players, id: \.id) { player in
                        PlayerRow(
                            player: player,
                            isLeader: model.isLeader(player),
                            onAdjust: { model.adjustScore(of: player, by: $0) }
                        )
                    }
                    .onDelete { offsets in
                        offsets.map { model.state.players[$0] }.forEach(model.removePlayer)
                    }
                }

                Section {
                    HStack {
                        TextField("Player name", text: $newPlayerName)
                            .onSubmit(addPlayer)
                        Button("Add", action: addPlayer)
                            .disabled(newPlayerName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .navigationTitle("Point Tracker")
            .toolbar {
                Button("Reset", role: .destructive, action: model.resetScores)
                    .disabled(model.state.players.isEmpty)
            }
        }
        .task { await model.observe() }
    }

    private func addPlayer() {
        if model.addPlayer(named: newPlayerName) {
            newPlayerName = ""
        }
    }
}

private struct PlayerRow: View {
    let player: Player
    let isLeader: Bool
    let onAdjust: (Int32) -> Void

    var body: some View {
        HStack {
            Text(player.name)
            if isLeader {
                Image(systemName: "crown.fill")
                    .foregroundStyle(.yellow)
                    .accessibilityLabel("Leader")
            }
            Spacer()
            Button("−") { onAdjust(-1) }
                .buttonStyle(.bordered)
                .accessibilityLabel("Subtract a point from \(player.name)")
            Text("\(player.score)")
                .font(.title2.monospacedDigit())
                .frame(minWidth: 44)
            Button("+") { onAdjust(1) }
                .buttonStyle(.bordered)
                .accessibilityLabel("Add a point to \(player.name)")
        }
    }
}

#Preview {
    ScoreboardView()
}
