import Shared
import SwiftUI

struct NewMatchView: View {
    private let onStarted: (Int64) -> Void
    @State private var viewModel: NewMatchViewModel
    @State private var state: NewMatchState
    @State private var newPlayerName = ""
    @State private var searchText = ""
    @State private var startFailed = false
    @State private var conflict: NameConflict?
    @Environment(\.dismiss) private var dismiss

    @State private var listScrollView = ScrollViewReference()
    @State private var scrollGeometry: ScrollGeometry?
    /// Empty space above the player list that pins it to the bottom of the screen while everything fits.
    @State private var pinningSpace: CGFloat = 0
    /// Layout captured just before toggling a player, used to keep the player list still.
    @State private var anchor: (geometry: ScrollGeometry, pinningSpace: CGFloat)?

    init(repository: TrackerRepository, gameId: Int64, onStarted: @escaping (Int64) -> Void) {
        self.onStarted = onStarted
        let viewModel = NewMatchViewModel(repository: repository, gameId: gameId)
        _viewModel = State(initialValue: viewModel)
        _state = State(initialValue: viewModel.currentState)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(state.selectedPlayers, id: \.key) { player in
                        HStack {
                            ColorPicker("Color for \(player.name)", selection: colorBinding(for: player), supportsOpacity: false)
                                .labelsHidden()
                                .accessibilityIdentifier("color-\(player.name)")
                            // First for accessibility: List names the reorder handle after the row's first element.
                            Text(player.name)
                                .accessibilitySortPriority(1)
                            Spacer()
                            Button("Remove \(player.name)", systemImage: "xmark.circle.fill") {
                                toggle(player.key)
                            }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("remove-\(player.name)")
                            // Room between the × and the reorder handle.
                            .padding(.trailing, 8)
                        }

                    }
                    .onMove { source, destination in
                        // SwiftUI's destination is an index before removal; the shared model wants the final index.
                        guard let from = source.first else { return }
                        viewModel.movePlayer(from: Int32(from), to: Int32(destination > from ? destination - 1 : destination))
                        refresh()
                    }
                    PlayerNameEntry(name: $newPlayerName, onAdd: addPlayer)
                        .background(EnclosingScrollViewFinder(reference: listScrollView))
                    // Keyed apart from the selected rows: a tapped suggestion becomes a selected row with the same player key,
                    // and List would otherwise reuse the suggestion's row, which has no reorder handle.
                    ForEach(viewModel.suggestions(query: newPlayerName), id: \.suggestionID) { option in
                        PlayerPickerRow(name: option.name, color: option.color, isSuggestion: true) {
                            viewModel.togglePlayer(key: option.key)
                            newPlayerName = ""
                            refresh()
                        }
                    }
                } header: {
                    Text("Players")
                }

                if !state.options.isEmpty {
                    Section {
                        let shownOptions = viewModel.optionsMatching(query: searchText)
                        PlayerSearchRows(query: $searchText, hasMatches: !shownOptions.isEmpty) {
                            ForEach(shownOptions, id: \.key) { option in
                                PlayerPickerRow(name: option.name, color: option.color, isSelected: option.isSelected) {
                                    toggle(option.key)
                                }
                            }
                        }
                    } header: {
                        VStack(alignment: .leading, spacing: 0) {
                            Color.clear.frame(height: pinningSpace)
                            Text("All Players")
                                // Keeps the two lists apart when the keyboard leaves no space to pin with.
                                .padding(.top, 12)
                        }
                    }
                }
            }
            // Always editing, so selected players show reorder handles without an Edit button. There is no onDelete:
            // players are removed with their × button or by unchecking them in the list below.
            .environment(\.editMode, .constant(.active))
            .onScrollGeometryChange(for: ScrollGeometry.self, of: { $0 }) { _, geometry in
                layOut(geometry)
                scrollGeometry = geometry
            }
            .navigationTitle("New Match")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") {
                        if let matchId = viewModel.start() {
                            onStarted(matchId.int64Value)
                        } else {
                            startFailed = true
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!state.canStart)
                }
            }
            .nameConflictSheet($conflict, resolver: viewModel) { clearNewPlayerName() }
            .alert("Couldn't Start Match", isPresented: $startFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("This game or the selected players may no longer be available.")
            }
        }
    }

    private func addPlayer() {
        if let conflict = viewModel.nameConflict(name: newPlayerName) {
            self.conflict = conflict
        } else if viewModel.addPlayer(name: newPlayerName) {
            clearNewPlayerName()
        }
    }

    private func clearNewPlayerName() {
        newPlayerName = ""
        refresh()
        // Tapping Add can make UIKit commit pending input back into the field after this update; clear again once it settles.
        Task { @MainActor in newPlayerName = "" }
    }

    /// Keeps the player list still under the user's finger as selected players are added above it.
    ///
    /// While everything fits on screen, `pinningSpace` fills the gap above the player list so it sits at the bottom,
    /// and a selection change grows or shrinks that space instead of moving the list. Once the content overflows, the
    /// list is held still by scrolling by however much the content above it grew or shrank.
    private func layOut(_ geometry: ScrollGeometry) {
        let visibleHeight = geometry.containerSize.height - geometry.contentInsets.top - geometry.contentInsets.bottom
        let naturalHeight = geometry.contentSize.height - pinningSpace
        let space = max(0, visibleHeight - naturalHeight)

        if let before = anchor, geometry.contentSize.height != before.geometry.contentSize.height {
            anchor = nil
            let heightBefore = before.geometry.contentSize.height
            let heightAfter = naturalHeight + space
            // A change the pinning space didn't absorb would move the list, so scroll by it instead.
            if let scrollView = listScrollView.scrollView {
                scroll(scrollView, to: before.geometry.contentOffset.y + heightAfter - heightBefore, contentHeight: heightAfter)
            }
        }
        // Ignore sub-pixel differences so layout can't oscillate.
        if abs(space - pinningSpace) > 0.1 {
            pinningSpace = space
        }
    }

    /// SwiftUI's scrollPosition has no effect on List, so this adjusts the underlying UIKit scroll view directly.
    private func scroll(_ scrollView: UIScrollView, to offset: CGFloat, contentHeight: CGFloat) {
        let top = -scrollView.adjustedContentInset.top
        let bottom = max(top, contentHeight + scrollView.adjustedContentInset.bottom - scrollView.bounds.height)
        let clamped = min(max(offset, top), bottom)
        if clamped != scrollView.contentOffset.y {
            scrollView.contentOffset.y = clamped
        }
    }

    /// Checks or unchecks a player, keeping the All Players list still.
    private func toggle(_ key: String) {
        if let scrollGeometry { anchor = (scrollGeometry, pinningSpace) }
        viewModel.togglePlayer(key: key)
        refresh()
    }

    private func colorBinding(for player: SelectedPlayer) -> Binding<Color> {
        Binding(
            get: { player.color.swiftUIColor },
            set: { color in
                guard let picked = PlayerColor(color) else { return }
                viewModel.setPlayerColor(key: player.key, color: picked)
                refresh()
            }
        )
    }

    private func refresh() {
        state = viewModel.currentState
    }
}

private extension PlayerOption {
    var suggestionID: String { "suggestion-\(key)" }
}
