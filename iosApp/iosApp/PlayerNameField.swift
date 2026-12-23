import SwiftUI
import UIKit

struct PlayerNameEntry: View {
    @Binding var name: String
    let onAdd: () -> Void

    var body: some View {
        HStack {
            PlayerNameField(text: $name, onSubmit: onAdd)
            Button("Add", action: onAdd)
                .buttonStyle(.borderedProminent)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
}

/// Submit without resigning focus so New Match can accept several names in a row.
/// Return on an empty field still closes the keyboard.
private struct PlayerNameField: UIViewRepresentable {
    @Binding var text: String
    let onSubmit: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.placeholder = String(localized: "New player")
        field.accessibilityLabel = field.placeholder
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.autocapitalizationType = .words
        field.returnKeyType = .done
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        if field.text != text {
            field.text = text
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: PlayerNameField

        init(parent: PlayerNameField) {
            self.parent = parent
        }

        @objc func editingChanged(_ field: UITextField) {
            parent.text = field.text ?? ""
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            if (field.text ?? "").trimmingCharacters(in: .whitespaces).isEmpty {
                field.resignFirstResponder()
            } else {
                parent.onSubmit()
            }
            return false
        }
    }
}
