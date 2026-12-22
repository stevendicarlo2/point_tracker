import SwiftUI
import UIKit

/// A score cell backed by `UITextField`.
///
/// SwiftUI's `onSubmit` resigns the focused field before the next one is focused, which makes the keyboard hide and
/// reappear. Here, Next keeps the current field as first responder (`textFieldShouldReturn` returns false) and the next
/// cell calls `becomeFirstResponder()` directly, so UIKit hands focus over without dismissing the keyboard.
///
/// The number pad has no minus or Return key, so every cell shares one `ScoreKeyboardBar` accessory providing them,
/// plus Add Round and Done.
/// Sharing a single instance keeps UIKit from swapping (and re-animating) the accessory when focus moves.
struct ScoreField: UIViewRepresentable {
    let cell: CellID
    let text: String
    /// Cursor color: the player's color.
    let tint: UIColor
    @Binding var focusedCell: CellID?
    let isAcceptable: (String) -> Bool
    /// The cell's saved score text, read when the cell loses focus so it shows the normalized value ("007" → "7").
    let savedText: () -> String
    let onChange: (String) -> Void
    let onAddRound: () -> Void
    let onReturn: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> ScoreTextField {
        let field = ScoreTextField()
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        field.keyboardType = .numberPad
        field.inputAccessoryView = ScoreKeyboardBar.shared
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartDashesType = .no
        field.smartQuotesType = .no
        field.smartInsertDeleteType = .no
        field.inlinePredictionType = .no
        field.textAlignment = .center
        field.font = .monospacedDigitSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .title3).pointSize, weight: .regular)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.text = text
        return field
    }

    func updateUIView(_ field: ScoreTextField, context: Context) {
        context.coordinator.parent = self
        field.tintColor = tint
        field.accessibilityIdentifier = "score-\(cell.round)-\(cell.column)"
        // Never overwrite what the user is typing; the model catches up as each keystroke is committed.
        if !field.isFirstResponder && field.text != text {
            field.text = text
        }
        field.wantsFocus = focusedCell == cell
        let shouldResign = focusedCell == nil
        // Changing the first responder moves the keyboard and calls back into the delegate, which updates SwiftUI
        // state; doing that during this view update makes SwiftUI report a layout cycle, so wait until it finishes.
        // The previous cell stays first responder until then, so the keyboard still never hides between cells.
        DispatchQueue.main.async {
            if field.wantsFocus {
                field.focusIfPossible()
            } else if shouldResign && field.isFirstResponder {
                field.resignFirstResponder()
            }
        }
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: ScoreField

        init(parent: ScoreField) {
            self.parent = parent
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            ScoreKeyboardBar.shared.activeField = textField
            if parent.focusedCell != parent.cell {
                parent.focusedCell = parent.cell
            }
        }

        func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
            let current = textField.text ?? ""
            guard let range = Range(range, in: current) else { return false }
            return parent.isAcceptable(current.replacingCharacters(in: range, with: string))
        }

        @objc func editingChanged(_ textField: UITextField) {
            parent.onChange(textField.text ?? "")
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            parent.onReturn()
            return false
        }

        /// Clears focus; the field resigns once SwiftUI applies it, and the keyboard goes away.
        func endEntry() {
            parent.focusedCell = nil
        }

        func textFieldDidEndEditing(_ textField: UITextField) {
            // Show the saved score: this normalizes input like "007" and drops unfinished input like a lone "-".
            textField.text = parent.savedText()
        }
    }
}

final class ScoreTextField: UITextField {
    var wantsFocus = false

    /// A newly added round's cell may be asked to focus before it is in a window; finish the handoff once it is.
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if wantsFocus {
            focusIfPossible()
        }
    }

    func focusIfPossible() {
        if window != nil && !isFirstResponder {
            becomeFirstResponder()
        }
    }
}

/// Keyboard accessory for score cells: a sign toggle and Next, which the number pad lacks, plus Add Round and Done.
/// A plain view with compact buttons rather than a `UIToolbar`, whose large bar buttons crowd the keyboard.
final class ScoreKeyboardBar: UIView {
    static let shared = ScoreKeyboardBar()

    weak var activeField: UITextField?

    private static let height: CGFloat = 46

    /// The bar's buttons sit beside the keyboard's keys, so they tick like keys when tapped.
    private let keyFeedback = UIImpactFeedbackGenerator(style: .light)

    private init() {
        super.init(frame: CGRect(x: 0, y: 0, width: 320, height: Self.height))
        autoresizingMask = .flexibleWidth
        let sign = Self.button(title: "−", prominent: false, action: UIAction { [weak self] _ in self?.key { $0.toggleSign() } })
        sign.accessibilityLabel = "Toggle negative"
        sign.accessibilityIdentifier = "toggle-sign"
        let addRound = Self.button(title: "Add Round", prominent: false, action: UIAction { [weak self] _ in self?.key { $0.addRound() } })
        addRound.accessibilityIdentifier = "add-round-entry"
        let done = Self.button(title: "Done", prominent: false, action: UIAction { [weak self] _ in self?.key { $0.finish() } })
        done.accessibilityIdentifier = "done-entry"
        let next = Self.button(title: "Next", prominent: true, action: UIAction { [weak self] _ in self?.key { $0.moveToNextCell() } })
        next.accessibilityIdentifier = "next-cell"
        let stack = UIStackView(arrangedSubviews: [sign, addRound, UIView(), done, next])
        stack.spacing = 8
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: layoutMarginsGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: Self.height)
    }

    private static func button(title: String, prominent: Bool, action: UIAction) -> UIButton {
        var config: UIButton.Configuration
        if #available(iOS 26.0, *) {
            config = prominent ? .prominentGlass() : .glass()
        } else {
            config = prominent ? .borderedProminent() : .bordered()
        }
        config.title = title
        config.cornerStyle = .capsule
        config.buttonSize = .medium
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 14, bottom: 6, trailing: 14)
        config.titleLineBreakMode = .byClipping
        let button = UIButton(configuration: config, primaryAction: action)
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
        return button
    }

    private func key(_ action: (ScoreKeyboardBar) -> Void) {
        keyFeedback.impactOccurred()
        action(self)
    }

    /// Adds an empty round; focus stays in the current cell.
    private func addRound() {
        (activeField?.delegate as? ScoreField.Coordinator)?.parent.onAddRound()
    }

    /// Ends score entry, like tapping outside the grid.
    private func finish() {
        guard let field = activeField else { return }
        (field.delegate as? ScoreField.Coordinator)?.endEntry()
    }

    private func toggleSign() {
        guard let field = activeField else { return }
        let current = field.text ?? ""
        let toggled = current.hasPrefix("-") ? String(current.dropFirst()) : "-" + current
        let range = NSRange(location: 0, length: (current as NSString).length)
        // Go through the delegate so the same validation as typing applies.
        guard field.delegate?.textField?(field, shouldChangeCharactersIn: range, replacementString: toggled) ?? true else { return }
        field.text = toggled
        field.sendActions(for: .editingChanged)
    }

    private func moveToNextCell() {
        guard let field = activeField else { return }
        _ = field.delegate?.textFieldShouldReturn?(field)
    }
}
