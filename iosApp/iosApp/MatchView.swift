import Shared
import SwiftUI

struct CellID: Hashable {
    let round: Int
    let column: Int
}

/// A column being dragged by its header. `translation` is the finger's horizontal travel since the drag began and
/// `scrolled` how far the grid has auto-scrolled since then; together they are the column's travel through the grid.
private struct ColumnDrag: Equatable {
    let playerId: Int64
    let startColumn: Int
    var translation: CGFloat
    var scrolled: CGFloat = 0
    /// The finger's horizontal position on screen, which drives auto-scrolling near the grid's edges.
    var fingerX: CGFloat

    var travel: CGFloat { translation + scrolled }
}

/// Scroll target for a score cell. Keyed by player rather than column so it survives column moves.
private struct CellAnchor: Hashable {
    let round: Int
    let playerId: Int64
}

struct MatchView: View {
    private let viewModel: MatchViewModel
    private let onStartRematch: (Int64) -> Void
    @State private var state: MatchState?
    @State private var focusedCell: CellID?
    @State private var columnDrag: ColumnDrag?
    @State private var isAddingPlayer = false
    @State private var isConfirmingRematch = false
    /// Set when a column is dropped on the trash column, to confirm removing that player from the match.
    @State private var playerToRemove: MatchPlayer?
    @State private var removeFailed = false
    /// Landscape shows the scoreboard display instead of the grid.
    @State private var isLandscape = false
    /// Rounds the scoreboard counts; nil for every round. Kept while turning between grid and scoreboard, and reset
    /// when an entered score changes.
    @State private var scoreboardRounds: Int?
    @State private var viewportFrame: CGRect = .zero
    @State private var gridScrollView = ScrollViewReference()
    @State private var autoScroll: Task<Void, Never>?
    /// The grid's horizontal scroll offset, mirrored by the header to keep it aligned with the columns.
    @State private var scrollX: CGFloat = 0

    private let roundLabelWidth: CGFloat = 28
    private let spacing: CGFloat = 8
    private let horizontalPadding: CGFloat = 16
    /// Narrowest a column gets before the grid scrolls sideways; fits a six-digit negative score.
    private let minColumnWidth: CGFloat = 80
    /// Dragging a column within this distance of the grid's edge scrolls the grid that way.
    private let autoScrollZone: CGFloat = 60
    private let maxAutoScrollStep: CGFloat = 14

    init(repository: TrackerRepository, matchId: Int64, onStartRematch: @escaping (Int64) -> Void) {
        let viewModel = MatchViewModel(repository: repository, matchId: matchId)
        self.viewModel = viewModel
        self.onStartRematch = onStartRematch
        _state = State(initialValue: viewModel.currentState)
    }

    var body: some View {
        Group {
            if let state {
                matchContent(state)
            } else {
                ContentUnavailableView("Match Deleted", systemImage: "list.number")
            }
        }
        .task {
            for await newState in viewModel.state {
                state = newState
            }
        }
    }

    private func matchContent(_ state: MatchState) -> some View {
        // GeometryReader takes the space offered by its parent, so content can never feed back into the orientation.
        GeometryReader { proxy in
            Group {
                if isLandscape {
                    ScoreboardDisplay(
                        standings: state.standings,
                        roundCount: state.rounds.count,
                        throughRound: $scoreboardRounds
                    ) {
                        viewModel.standingsThrough(roundCount: Int32($0))
                    }
                } else {
                    grid(state)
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
        .onChange(of: state.enteredScoresKey) { scoreboardRounds = nil }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            autoScroll?.cancel()
        }
        .toolbar(isLandscape ? .hidden : .visible, for: .navigationBar)
        .statusBarHidden(isLandscape)
        .persistentSystemOverlays(isLandscape ? .hidden : .automatic)
        .navigationTitle(state.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem {
                Button("Add Player", systemImage: "person.badge.plus") {
                    focusedCell = nil
                    isAddingPlayer = true
                }
            }
            ToolbarItem {
                Button("New Match with Same Players", systemImage: "arrow.clockwise") {
                    focusedCell = nil
                    isConfirmingRematch = true
                }
            }
        }
        .alert("Start a New Match?", isPresented: $isConfirmingRematch) {
            Button("Start New Match") {
                if let matchId = viewModel.startRematch() {
                    onStartRematch(matchId.int64Value)
                }
            }
            .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Start a new match with the same players? This match and its scores will stay in your history.")
        }
        .sheet(isPresented: $isAddingPlayer) {
            AddPlayerSheet(
                state: state,
                onAddExisting: { viewModel.addExistingPlayer(playerId: $0) },
                onAddNew: { viewModel.addPlayer(name: $0) }
            )
        }
        .alert("Remove Player?", isPresented: isConfirmingRemoval, presenting: playerToRemove) { player in
            Button("Remove", role: .destructive) { removePlayer(player) }
            Button("Cancel", role: .cancel) {}
        } message: { player in
            Text("Remove \(player.name) from this match? All of their scores in this match will be permanently deleted. Their player profile will be kept.")
        }
        .alert("Couldn't Remove Player", isPresented: $removeFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This player is no longer in the match, or is the only player left.")
        }
        .gridHaptics(
            draggedPlayer: columnDrag?.playerId,
            playerIds: state.players.map(\.id),
            isOverTrash: isDragOverTrash,
            roundCount: state.rounds.count
        )
    }

    private var isConfirmingRemoval: Binding<Bool> {
        Binding(get: { playerToRemove != nil }, set: { if !$0 { playerToRemove = nil } })
    }

    private func removePlayer(_ player: MatchPlayer) {
        withAnimation(.snappy) {
            removeFailed = !viewModel.removePlayer(playerId: player.id)
            refresh()
        }
    }

    /// Compares the full screen, safe areas included, so the keyboard shrinking the view never counts as landscape.
    private func isFullScreenLandscape(_ proxy: GeometryProxy) -> Bool {
        let insets = proxy.safeAreaInsets
        return proxy.size.width + insets.leading + insets.trailing > proxy.size.height + insets.top + insets.bottom
    }

    /// Columns share the screen width, but never get narrower than `minColumnWidth`; then the grid scrolls sideways.
    private var columnWidth: CGFloat {
        let count = CGFloat(max(state?.players.count ?? 0, 1))
        let available = viewportWidth - 2 * horizontalPadding - roundLabelWidth - spacing * count
        return max(minColumnWidth, (available / count).rounded(.down))
    }

    private var columnStep: CGFloat { columnWidth + spacing }

    private var viewportWidth: CGFloat { viewportFrame.width }

    /// While a column is dragged, an extra column past the last one removes the player when they're dropped on it.
    private var showsTrashColumn: Bool {
        columnDrag != nil && state?.canRemovePlayers == true
    }

    /// Whether the dragged column has travelled at least halfway into the trash column, one slot past the last.
    /// Reaching the last column itself only moves the player there.
    private var isDragOverTrash: Bool {
        guard showsTrashColumn, let state, let drag = columnDrag, columnStep > 0 else { return false }
        return drag.startColumn + Int((drag.travel / columnStep).rounded()) >= state.players.count
    }

    private func trashCell(height: CGFloat?) -> some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color.red.opacity(isDragOverTrash ? 0.3 : 0.1))
            .frame(width: columnWidth, height: height)
            .transition(.opacity)
            .accessibilityHidden(true)
    }

    private func grid(_ state: MatchState) -> some View {
        VStack(spacing: 0) {
            // Outside the scroll view so it stays at the top; offset to follow the grid sideways.
            row(label: "") {
                ForEach(state.players, id: \.id) { player in
                    header(for: player, canRemove: state.canRemovePlayers)
                }
                if showsTrashColumn {
                    Image(systemName: isDragOverTrash ? "trash.fill" : "trash")
                        .font(.headline)
                        .foregroundStyle(.red)
                        .frame(width: columnWidth)
                        .frame(minHeight: 32)
                        .background(Color.red.opacity(isDragOverTrash ? 0.3 : 0.1), in: .rect(cornerRadius: 8))
                        .transition(.opacity)
                        .accessibilityLabel("Remove from Match")
                        .accessibilityIdentifier("remove-column")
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
                            row(label: "\(round.number)", onDelete: round.isDeletable ? { deleteRound(roundIndex) } : nil) {
                                // Keyed by player so a moved column's fields travel with it instead of swapping text.
                                ForEach(Array(state.players.enumerated()), id: \.element.id) { column, player in
                                    scoreField(CellID(round: roundIndex, column: column), text: round.cells[column], player: player)
                                        .id(CellAnchor(round: roundIndex, playerId: player.id))
                                        .columnDragStyle(offset: dragOffset(for: player))
                                }
                                if showsTrashColumn {
                                    trashCell(height: 44)
                                }
                            }
                        }
                        Divider()
                        totalsRow(state)
                        if focusedCell == nil {
                            Button("Add Round", systemImage: "plus", action: addRound)
                                .frame(width: viewportWidth)
                                .offset(x: scrollX)
                                .accessibilityIdentifier("add-round-grid")
                        }
                    }
                    .padding(.vertical, spacing)
                    .frame(minWidth: viewportWidth, alignment: .leading)
                    .background(EnclosingScrollViewFinder(reference: gridScrollView))
                }
                .defaultScrollAnchor(.topLeading)
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { viewportFrame = $0 }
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

    private func addRound() {
        // Animate the whole layout change; otherwise the new row jumps while the button's own press animation lags
        // behind it.
        withAnimation(.snappy(duration: 0.25)) {
            viewModel.addRound()
            refresh()
        }
    }

    private func deleteRound(_ round: Int) {
        withAnimation(.snappy(duration: 0.25)) {
            guard viewModel.deleteRound(round: Int32(round)) else { return }
            // Keep focus on the same cell as rows below the deleted one move up.
            if let cell = focusedCell {
                if cell.round == round {
                    focusedCell = nil
                } else if cell.round > round {
                    focusedCell = CellID(round: cell.round - 1, column: cell.column)
                }
            }
            refresh()
        }
    }

    private func totalsRow(_ state: MatchState) -> some View {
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
            if showsTrashColumn {
                trashCell(height: nil)
            }
        }
    }

    /// Long-press a header to pick up its column, then drag sideways to move it, or past the last column to remove it.
    private func header(for player: MatchPlayer, canRemove: Bool) -> some View {
        let isDragging = columnDrag?.playerId == player.id
        let dragTint = isDragOverTrash ? Color.red : Color.accentColor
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
                    RoundedRectangle(cornerRadius: 8).fill(dragTint.opacity(0.2))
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
                        updateColumnDrag(
                            player: player,
                            translation: drag?.translation.width ?? 0,
                            fingerX: drag?.location.x ?? viewportFrame.midX
                        )
                    }
                    .onEnded { _ in
                        let removing = isDragOverTrash
                        autoScroll?.cancel()
                        autoScroll = nil
                        withAnimation(.snappy) { columnDrag = nil }
                        if removing { playerToRemove = player }
                    }
            )
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("header-\(player.name)")
            .accessibilityHint("Touch and hold, then drag to move this column")
            .accessibilityActions {
                if canRemove {
                    Button("Remove from Match") { playerToRemove = player }
                }
            }
    }

    private func updateColumnDrag(player: MatchPlayer, translation: CGFloat, fingerX: CGFloat) {
        guard let column = state?.players.firstIndex(where: { $0.id == player.id }) else { return }
        if columnDrag == nil {
            // Leave score entry first: focus is tracked by position, which a column move would invalidate.
            focusedCell = nil
            withAnimation(.snappy) {
                columnDrag = ColumnDrag(playerId: player.id, startColumn: column, translation: 0, fingerX: fingerX)
            }
            startAutoScroll()
        }
        guard var drag = columnDrag, drag.playerId == player.id else { return }
        drag.translation = translation
        drag.fingerX = fingerX
        columnDrag = drag
        moveDraggedColumnUnderFinger()
    }

    /// While a column is dragged near either edge of the grid, scrolls that way (faster nearer the edge) and keeps
    /// the column under the finger.
    private func startAutoScroll() {
        autoScroll?.cancel()
        autoScroll = Task { @MainActor in
            while !Task.isCancelled, var drag = columnDrag {
                if let scrollView = gridScrollView.scrollView {
                    let step = autoScrollStep(fingerX: drag.fingerX)
                    let inset = scrollView.adjustedContentInset
                    let minX = -inset.left
                    let maxX = max(minX, scrollView.contentSize.width - scrollView.bounds.width + inset.right)
                    let x = min(max(scrollView.contentOffset.x + step, minX), maxX)
                    let applied = x - scrollView.contentOffset.x
                    if applied != 0 {
                        scrollView.contentOffset.x = x
                        scrollX = x + inset.left
                        drag.scrolled += applied
                        columnDrag = drag
                        moveDraggedColumnUnderFinger()
                    }
                }
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    private func autoScrollStep(fingerX: CGFloat) -> CGFloat {
        let fromLeading = fingerX - viewportFrame.minX
        let fromTrailing = viewportFrame.maxX - fingerX
        if fromLeading < autoScrollZone { return -maxAutoScrollStep * (1 - max(fromLeading, 0) / autoScrollZone) }
        if fromTrailing < autoScrollZone { return maxAutoScrollStep * (1 - max(fromTrailing, 0) / autoScrollZone) }
        return 0
    }

    /// Moves the dragged player to whichever column slot their header has travelled to.
    private func moveDraggedColumnUnderFinger() {
        guard let state, let drag = columnDrag, columnStep > 0,
              let column = state.players.firstIndex(where: { $0.id == drag.playerId }) else { return }
        let target = min(max(drag.startColumn + Int((drag.travel / columnStep).rounded()), 0), state.players.count - 1)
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
              let column = state?.players.firstIndex(where: { $0.id == player.id }) else { return nil }
        return drag.travel - CGFloat(column - drag.startColumn) * columnStep
    }

    private func row(label: String, onDelete: (() -> Void)? = nil, @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: spacing) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: roundLabelWidth, height: onDelete == nil ? nil : 44)
                .contentShape(.rect)
                .contextMenu {
                    // Rows that can't be deleted get no menu at all: an empty menu isn't presented.
                    if let onDelete {
                        Button("Delete Round", systemImage: "trash", role: .destructive, action: onDelete)
                    }
                }
                .accessibilityIdentifier("round-label-\(label)")
            content()
        }
        .padding(.horizontal, horizontalPadding)
    }

    private func scoreField(_ cell: CellID, text: String, player: MatchPlayer) -> some View {
        ScoreField(
            cell: cell,
            text: text,
            tint: UIColor(player.color.swiftUIColor),
            focusedCell: $focusedCell,
            isAcceptable: { viewModel.isAcceptableInput(text: $0) },
            savedText: { viewModel.cellText(round: Int32(cell.round), column: Int32(cell.column)) },
            onChange: { newText in
                _ = viewModel.setScore(round: Int32(cell.round), column: Int32(cell.column), text: newText)
                refresh()
            },
            onAddRound: addRound,
            onReturn: {
                guard let next = viewModel.advance(round: Int32(cell.round), column: Int32(cell.column)) else { return }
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
        guard let state, let cell, state.players.indices.contains(cell.column) else { return }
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

    /// Haptics for the score grid; see docs/features.md.
    func gridHaptics(draggedPlayer: Int64?, playerIds: [Int64], isOverTrash: Bool, roundCount: Int) -> some View {
        let isDragging = draggedPlayer != nil
        let pickUp: (Int64?, Int64?) -> Bool = { _, new in new != nil }
        let setDown: (Int64?, Int64?) -> Bool = { old, new in old != nil && new == nil }
        let passes: ([Int64], [Int64]) -> Bool = { _, _ in isDragging }
        let crossesTrash: (Bool, Bool) -> Bool = { _, _ in isDragging }
        let roundAdded: (Int, Int) -> Bool = { old, new in new > old }
        return self
            // Picking up a column, then each neighbour it passes or the trash column edge it crosses, then setting it down.
            .sensoryFeedback(SensoryFeedback.impact(weight: .medium), trigger: draggedPlayer, condition: pickUp)
            .sensoryFeedback(SensoryFeedback.selection, trigger: playerIds, condition: passes)
            .sensoryFeedback(SensoryFeedback.selection, trigger: isOverTrash, condition: crossesTrash)
            .sensoryFeedback(SensoryFeedback.impact(weight: .light), trigger: draggedPlayer, condition: setDown)
            // A new round row appearing, from Add Round or from Next in the last cell.
            .sensoryFeedback(SensoryFeedback.impact(flexibility: .soft), trigger: roundCount, condition: roundAdded)
    }
}
