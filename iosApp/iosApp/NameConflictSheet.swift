import Shared
import SwiftUI

/// Shown when a name typed for someone new already belongs to a saved player. Names stay unique, so the user either
/// uses the existing player (when that still makes sense here) or gives one of the two a different name.
struct NameConflictSheet: View {
    let conflict: NameConflict
    let resolver: any NameConflictResolver
    /// Whether to dismiss this sheet once the conflict is resolved, rather than leaving it to `onResolved`.
    let dismissesItself: Bool
    /// Called once the conflict is resolved.
    let onResolved: () -> Void

    @State private var newName: String
    @State private var failed = false
    @Environment(\.dismiss) private var dismiss

    init(
        conflict: NameConflict,
        resolver: any NameConflictResolver,
        dismissesItself: Bool,
        onResolved: @escaping () -> Void
    ) {
        self.conflict = conflict
        self.resolver = resolver
        self.dismissesItself = dismissesItself
        self.onResolved = onResolved
        _newName = State(initialValue: conflict.typedName)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    existingPlayerRow
                    if let explanation {
                        Text(explanation)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text(existingHeader)
                }

                Section {
                    TextField("New name", text: $newName)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("conflict-new-name")
                    // Only offered once the field holds a name both players could use.
                    if problem == nil {
                        Button("Add new player as “\(trimmedName)”") {
                            resolve { resolver.addUnderNewName(conflict: conflict, newName: newName) }
                        }
                        Button("Rename existing \(existing.name) to “\(trimmedName)”") {
                            resolve { resolver.renameExistingPlayer(conflict: conflict, newName: newName) }
                        }
                    }
                } header: {
                    Text("Or use a different name")
                } footer: {
                    Text(differentNameFooter)
                }
            }
            .navigationTitle("Name Already Used")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .alert("Couldn't Use That Name", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The players may have changed. Cancel and try again.")
            }
        }
        .presentationDetents([.medium, .large])
        // Scroll within the half-height sheet instead of first expanding it.
        .presentationContentInteraction(.scrolls)
    }

    private var existing: ExistingPlayer { conflict.existing }

    private var trimmedName: String { newName.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var problem: NameProblem? { resolver.problemWithNewName(name: newName) }

    private var details: String {
        let matches = matchesPlayed(existing.matchCount)
        return existing.isDeleted ? "\(matches) · Deleted" : matches
    }

    private var playerSummary: some View {
        HStack {
            PlayerColorDot(color: existing.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(existing.name)
                Text(details)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// The existing player, tappable with a trailing icon when they can be used here.
    @ViewBuilder
    private var existingPlayerRow: some View {
        switch conflict.option {
        case .add, .restore:
            let isRestoring = conflict.option == .restore
            Button {
                resolve { resolver.useExistingPlayer(conflict: conflict) }
            } label: {
                HStack {
                    playerSummary
                    Spacer()
                    Image(systemName: isRestoring ? "arrow.uturn.backward.circle.fill" : "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(Color.accentColor)
                }
            }
            .tint(.primary)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("\(existingHeader): \(existing.name), \(details)"))
            .accessibilityIdentifier(isRestoring ? "restore-existing" : "select-existing")
        default:
            playerSummary.accessibilityElement(children: .combine)
        }
    }

    private var existingHeader: String {
        switch conflict.option {
        case .add: "Select existing player"
        case .restore: "Restore existing player"
        default: "Existing player"
        }
    }

    private var explanation: String? {
        switch conflict.option {
        case .alreadyPlaying: "\(existing.name) is already in this match."
        case .alreadyListed: "\(existing.name) is already a player."
        default: nil
        }
    }

    private var differentNameFooter: String {
        switch problem {
        case .blank:
            return "Enter a name."
        case .taken where trimmedName.caseInsensitiveCompare(conflict.typedName) == .orderedSame:
            return "Change the name so the two players can be told apart."
        case .taken:
            return "“\(trimmedName)” is already used too."
        case nil:
            return "Renaming changes \(existing.name)'s name everywhere, including past matches, then adds the new player as “\(conflict.typedName)”."
        }
    }

    private func resolve(_ action: () -> Bool) {
        if action() {
            onResolved()
            if dismissesItself { dismiss() }
        } else {
            failed = true
        }
    }
}

extension NameConflict: @retroactive Identifiable {}

extension View {
    /// Presents a [NameConflictSheet] while `conflict` is set. `onResolved` runs once the sheet has finished
    /// dismissing.
    func nameConflictSheet(
        _ conflict: Binding<NameConflict?>,
        resolver: any NameConflictResolver,
        onResolved: @escaping () -> Void = {}
    ) -> some View {
        modifier(NameConflictSheetModifier(conflict: conflict, resolver: resolver, onResolved: onResolved))
    }

    /// Presents a [NameConflictSheet] from another sheet, and closes both together once the conflict is resolved:
    /// dismissing the sheet underneath takes this one with it in a single animation.
    func nameConflictSheet(
        _ conflict: Binding<NameConflict?>,
        resolver: any NameConflictResolver,
        thenDismissing presenter: DismissAction
    ) -> some View {
        sheet(item: conflict) { conflict in
            NameConflictSheet(conflict: conflict, resolver: resolver, dismissesItself: false) { presenter() }
        }
    }
}

private struct NameConflictSheetModifier: ViewModifier {
    @Binding var conflict: NameConflict?
    let resolver: any NameConflictResolver
    let onResolved: () -> Void
    @State private var resolved = false

    func body(content: Content) -> some View {
        content.sheet(item: $conflict, onDismiss: {
            if resolved {
                resolved = false
                onResolved()
            }
        }) { conflict in
            NameConflictSheet(conflict: conflict, resolver: resolver, dismissesItself: true) { resolved = true }
        }
    }
}
