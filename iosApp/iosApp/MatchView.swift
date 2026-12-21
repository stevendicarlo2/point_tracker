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

/// Scroll target for a score cell. Keyed by player rather than column so it survives column moves.
private struct CellAnchor: Hashable {
    let round: Int
    let playerId: Int64
}

struct MatchView: View {
    private let viewModel: MatchViewModel
    @State private var state: MatchState
    @State private var focusedCell: CellID?
    @State private var columnDrag: ColumnDrag?
    @State private var isAddingPlayer = false
    /// Landscape shows the scoreboard display instead of the grid.
    @State private var isLandscape = false
    @State private var viewportWidth: CGFloat = 0
    /// The grid's horizontal scroll offset, mirrored by the header row so names stay above their columns.
    @State private var scrollX: CGFloat = 0

    private let roundLabelWidth: CGFloat = 28
    private let spacing: CGFloat = 8
    private let horizontalPadding: CGFloat = 16
    /// Narrowest a column gets before the grid scrolls sideways; fits a six-digit negative score.
    private let minColumnWidth: CGFloat = 80

    init(repository: TrackerRepository, matchId: Int64) {
        let viewModel = MatchViewModel(repository: repository, matchId: matchId)
        self.viewModel = viewModel
        _state = State(initialValue: viewModel.currentState)
    }

    var body: some View {
        // GeometryReader takes the space offered by its parent, so content can never feed back into the orientation.
        GeometryReader { proxy in
            Group {
                if isLandscape {
                    ScoreboardDisplay(standings: state.standings)
                } else {
                    grid
                }
            }
            .onChange(of: isFullScreenLandscape(proxy), initial: true) { _, landscape in isLandscape = landscape }
        }
        .onChange(of: isLandscape, initial: true) { _, landscape in
            if landscape {
                focusedCell = nil
                columnDrag = nil
            }
            // A scoreboard on the table shouldn't let the screen lock.
            UIApplication.shared.isIdleTimerDisabled = landscape
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .toolbar(isLandscape ? .hidden : .visible, for: .navigationBar)
        .statusBarHidden(isLandscape)
        .persistentSystemOverlays(isLandscape ? .hidden : .automatic)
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

    /// Compares the full screen, safe areas included, so the keyboard shrinking the view never counts as landscape.
    private func isFullScreenLandscape(_ proxy: GeometryProxy) -> Bool {
        let insets = proxy.safeAreaInsets
        return proxy.size.width + insets.leading + insets.trailing > proxy.size.height + insets.top + insets.bottom
    }

    /// Columns share the screen width, but never get narrower than `minColumnWidth`; then the grid scrolls sideways.
    private var columnWidth: CGFloat {
        let count = CGFloat(max(state.players.count, 1))
        let available = viewportWidth - 2 * horizontalPadding - roundLabelWidth - spacing * count
        return max(minColumnWidth, (available / count).rounded(.down))
    }

    private var columnStep: CGFloat { columnWidth + spacing }

    private var grid: some View {
        VStack(spacing: 0) {
            // Outside the scroll view so it stays at the top; offset to follow the grid sideways.
            row(label: "") {
                ForEach(state.players, id: \.id) { player in
                    header(for: player)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            .offset(x: -scrollX)
            // minWidth 0 so the full-width header row can't widen the screen; the overflow is clipped.
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, spacing)
            .clipped()
            .zIndex(1)
            Divider()

            ScrollViewReader { proxy in
                ScrollView([.horizontal, .vertical]) {
                    VStack(alignment: .leading, spacing: spacing) {
                        ForEach(Array(state.rounds.enumerated()), id: \.offset) { roundIndex, round in
                            row(label: "\(round.number)") {
                                // Keyed by player so a moved column's fields travel with it instead of swapping text.
                                ForEach(Array(state.players.enumerated()), id: \.element.id) { column, player in
                                    scoreField(CellID(round: roundIndex, column: column), text: round.cells[column], player: player)
                                        .id(CellAnchor(round: roundIndex, playerId: player.id))
                                        .columnDragStyle(offset: dragOffset(for: player))
                                }
                            }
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
                        // Centred on screen rather than in the (possibly wider) grid, so it stays visible.
                        .frame(width: viewportWidth)
                        .offset(x: scrollX)
                        .padding(.top, spacing)
                    }
                    .padding(.vertical, spacing)
                    .frame(minWidth: viewportWidth, alignment: .leading)
                    .background(EnclosingScrollViewFinder { $0.isDirectionalLockEnabled = true })
                }
                .defaultScrollAnchor(.topLeading)
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.x + $0.contentInsets.leading } action: { _, x in
                    scrollX = x
                }
                .onChange(of: focusedCell) { _, cell in
                    scroll(proxy, to: cell)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                    scroll(proxy, to: focusedCell)
                }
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
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: columnWidth)
                    .columnDragStyle(offset: dragOffset(for: player))
            }
        }
    }

    /// Long-press a header to pick up its column, then drag sideways to move it.
    private func header(for player: MatchPlayer) -> some View {
        let isDragging = columnDrag?.playerId == player.id
        return VStack(spacing: 4) {
            Text(player.name)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Capsule()
                .fill(player.color.swiftUIColor)
                .frame(height: 4)
                .padding(.horizontal, 6)
        }
            .frame(width: columnWidth)
            .frame(minHeight: 32)
            .background {
                if isDragging {
                    RoundedRectangle(cornerRadius: 8).fill(.tint.opacity(0.2))
                }
            }
            .scaleEffect(isDragging ? 1.08 : 1)
            .columnDragStyle(offset: dragOffset(for: player))
            .contentShape(.rect)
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
            .accessibilityElement(children: .combine)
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
        .padding(.horizontal, horizontalPadding)
    }

    private func scoreField(_ cell: CellID, text: String, player: MatchPlayer) -> some View {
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
        .frame(width: columnWidth, height: 44)
        .background(player.color.swiftUIColor.opacity(0.15), in: .rect(cornerRadius: 8))
        .overlay {
            if focusedCell == cell {
                RoundedRectangle(cornerRadius: 8).stroke(player.color.swiftUIColor, lineWidth: 2)
            }
        }
    }

    /// Scrolls just enough, in both directions, to reveal the focused cell.
    private func scroll(_ proxy: ScrollViewProxy, to cell: CellID?) {
        guard let cell, state.players.indices.contains(cell.column) else { return }
        withAnimation { proxy.scrollTo(CellAnchor(round: cell.round, playerId: state.players[cell.column].id)) }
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
