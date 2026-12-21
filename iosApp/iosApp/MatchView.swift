import Shared
import SwiftUI

struct CellID: Hashable {
    let round: Int
    let column: Int
}

/// A column being dragged by its header. `translation` is the finger's horizontal travel since the drag began.
private struct ColumnDrag: Equatable {
    let playerId: Int64
    let startColumn: Int
    var translation: CGFloat
}

struct MatchView: View {
    private let viewModel: MatchViewModel
    @State private var state: MatchState
    @State private var focusedCell: CellID?
    @State private var columnDrag: ColumnDrag?
    /// Distance between neighbouring column centres, measured from the header cells.
    @State private var columnStep: CGFloat = 0
    @State private var isAddingPlayer = false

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
                ForEach(state.players, id: \.id) { player in
                    header(for: player)
                }
            }
            .padding(.vertical, spacing)
            .zIndex(1)
            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: spacing) {
                        ForEach(Array(state.rounds.enumerated()), id: \.offset) { roundIndex, round in
                            row(label: "\(round.number)") {
                                // Keyed by player so a moved column's fields travel with it instead of swapping text.
                                ForEach(Array(state.players.enumerated()), id: \.element.id) { column, player in
                                    scoreField(CellID(round: roundIndex, column: column), text: round.cells[column])
                                        .columnDragStyle(offset: dragOffset(for: player))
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
                ToolbarItem {
                    Button("Done") { focusedCell = nil }
                }
            }
            ToolbarItem {
                Button("Add Player", systemImage: "person.badge.plus") {
                    focusedCell = nil
                    isAddingPlayer = true
                }
            }
        }
        .sheet(isPresented: $isAddingPlayer) {
            AddPlayerSheet(
                players: state.addablePlayers,
                onAddExisting: { viewModel.addExistingPlayer(playerId: $0) },
                onAddNew: { viewModel.addPlayer(name: $0) }
            )
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: columnDrag?.playerId) { _, new in new != nil }
        .sensoryFeedback(.selection, trigger: state.players.map(\.id)) { _, _ in columnDrag != nil }
        .task {
            for await newState in viewModel.state {
                state = newState
            }
        }
    }

    private var totalsRow: some View {
        row(label: "Σ") {
            ForEach(Array(state.players.enumerated()), id: \.element.id) { column, player in
                let total = state.totals[column]
                Text("\(total.points)")
                    .font(.title3.monospacedDigit().weight(total.isLeader ? .bold : .regular))
                    .foregroundStyle(total.isLeader ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                    .frame(maxWidth: .infinity)
                    .columnDragStyle(offset: dragOffset(for: player))
            }
        }
    }

    /// Long-press a header to pick up its column, then drag sideways to move it.
    private func header(for player: MatchPlayer) -> some View {
        let isDragging = columnDrag?.playerId == player.id
        return Text(player.name)
            .font(.headline)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, minHeight: 32)
            .background {
                if isDragging {
                    RoundedRectangle(cornerRadius: 8).fill(.tint.opacity(0.2))
                }
            }
            .scaleEffect(isDragging ? 1.08 : 1)
            .columnDragStyle(offset: dragOffset(for: player))
            .contentShape(.rect)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { columnStep = $0 + spacing }
            .gesture(
                LongPressGesture(minimumDuration: 0.3)
                    // Global space: the header itself moves while dragging, so local translation would drift.
                    .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
                    .onChanged { value in
                        guard case .second(true, let drag) = value else { return }
                        updateColumnDrag(player: player, translation: drag?.translation.width ?? 0)
                    }
                    .onEnded { _ in
                        withAnimation(.snappy) { columnDrag = nil }
                    }
            )
            .accessibilityIdentifier("header-\(player.name)")
            .accessibilityHint("Touch and hold, then drag to move this column")
    }

    private func updateColumnDrag(player: MatchPlayer, translation: CGFloat) {
        guard let column = state.players.firstIndex(where: { $0.id == player.id }) else { return }
        if columnDrag == nil {
            // Leave score entry first: focus is tracked by position, which a column move would invalidate.
            focusedCell = nil
            withAnimation(.snappy) { columnDrag = ColumnDrag(playerId: player.id, startColumn: column, translation: 0) }
        }
        guard var drag = columnDrag, drag.playerId == player.id, columnStep > 0 else { return }
        drag.translation = translation
        columnDrag = drag
        let target = min(max(drag.startColumn + Int((translation / columnStep).rounded()), 0), state.players.count - 1)
        if target != column {
            withAnimation(.snappy) {
                viewModel.movePlayer(from: Int32(column), to: Int32(target))
                refresh()
            }
        }
    }

    /// How far a column is pulled from its slot: the finger's travel, minus the slots it has already moved through.
    /// Nil when this player's column is not being dragged.
    private func dragOffset(for player: MatchPlayer) -> CGFloat? {
        guard let drag = columnDrag, drag.playerId == player.id,
              let column = state.players.firstIndex(where: { $0.id == player.id }) else { return nil }
        return drag.translation - CGFloat(column - drag.startColumn) * columnStep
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

private extension View {
    /// Lifts a dragged column above its neighbours and follows the finger.
    func columnDragStyle(offset: CGFloat?) -> some View {
        self.offset(x: offset ?? 0).zIndex(offset == nil ? 0 : 1)
    }
}
