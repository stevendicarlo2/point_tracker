import Shared
import SwiftUI

struct CellID: Hashable {
    let round: Int
    let column: Int
}

struct MatchView: View {
    private let viewModel: MatchViewModel
    @State private var state: MatchState
    @State private var focusedCell: CellID?

    private let roundLabelWidth: CGFloat = 28
    private let spacing: CGFloat = 8

    init(repository: TrackerRepository, matchId: Int64) {
        let viewModel = MatchViewModel(repository: repository, matchId: matchId)
        self.viewModel = viewModel
        _state = State(initialValue: viewModel.currentState)
    }

    var body: some View {
        VStack(spacing: 0) {
            row(label: "") {
                ForEach(Array(state.playerNames.enumerated()), id: \.offset) { _, name in
                    Text(name)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, spacing)
            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: spacing) {
                        ForEach(Array(state.rounds.enumerated()), id: \.offset) { roundIndex, round in
                            row(label: "\(round.number)") {
                                ForEach(Array(round.cells.enumerated()), id: \.offset) { column, text in
                                    scoreField(CellID(round: roundIndex, column: column), text: text)
                                }
                            }
                            .id(roundIndex)
                        }
                        Divider()
                        totalsRow
                        Button("Add Round", systemImage: "plus") {
                            // Animate the whole layout change; otherwise the new row and totals jump while the
                            // button's own press animation makes it trail behind, overlapping the totals.
                            withAnimation(.snappy(duration: 0.25)) {
                                viewModel.addRound()
                                refresh()
                            }
                        }
                        .padding(.top, spacing)
                    }
                    .padding(.vertical, spacing)
                }
                .onChange(of: focusedCell) { _, cell in
                    scroll(proxy, to: cell)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                    scroll(proxy, to: focusedCell)
                }
            }
        }
        .navigationTitle(state.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if focusedCell != nil {
                Button("Done") { focusedCell = nil }
            }
        }
        .task {
            for await newState in viewModel.state {
                state = newState
            }
        }
    }

    private var totalsRow: some View {
        row(label: "Σ") {
            ForEach(Array(state.totals.enumerated()), id: \.offset) { _, total in
                Text("\(total.points)")
                    .font(.title3.monospacedDigit().weight(total.isLeader ? .bold : .regular))
                    .foregroundStyle(total.isLeader ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func row(label: String, @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: spacing) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: roundLabelWidth)
            content()
        }
        .padding(.horizontal)
    }

    private func scoreField(_ cell: CellID, text: String) -> some View {
        ScoreField(
            cell: cell,
            text: text,
            focusedCell: $focusedCell,
            isAcceptable: { viewModel.isAcceptableInput(text: $0) },
            savedText: { viewModel.cellText(round: Int32(cell.round), column: Int32(cell.column)) },
            onChange: { newText in
                _ = viewModel.setScore(round: Int32(cell.round), column: Int32(cell.column), text: newText)
                refresh()
            },
            onReturn: {
                let next = viewModel.advance(round: Int32(cell.round), column: Int32(cell.column))
                refresh()
                focusedCell = CellID(round: Int(next.round), column: Int(next.column))
            }
        )
        .frame(height: 44)
        .frame(maxWidth: .infinity)
        .background(.fill.tertiary, in: .rect(cornerRadius: 8))
        .overlay {
            if focusedCell == cell {
                RoundedRectangle(cornerRadius: 8).stroke(.tint, lineWidth: 2)
            }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, to cell: CellID?) {
        guard let cell else { return }
        withAnimation { proxy.scrollTo(cell.round) }
    }

    /// Applies shared state immediately so a newly added round exists in the same update that focuses it.
    private func refresh() {
        state = viewModel.currentState
    }
}
