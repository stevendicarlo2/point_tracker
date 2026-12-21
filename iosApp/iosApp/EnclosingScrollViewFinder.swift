import SwiftUI
import UIKit

/// Holds the UIKit scroll view behind a SwiftUI scroll view or `List`. A plain class so updating it never re-renders the view.
final class ScrollViewReference {
    weak var scrollView: UIScrollView?
}

/// Place in the background of scroll view content (such as a `List` row) to find the hosting `UIScrollView`, for
/// behaviour SwiftUI can't express, such as precise offsets.
struct EnclosingScrollViewFinder: UIViewRepresentable {
    let reference: ScrollViewReference

    func makeUIView(context: Context) -> FinderView {
        FinderView(reference: reference)
    }

    func updateUIView(_ view: FinderView, context: Context) {}

    final class FinderView: UIView {
        private let reference: ScrollViewReference

        init(reference: ScrollViewReference) {
            self.reference = reference
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil, reference.scrollView == nil else { return }
            var view = superview
            while let current = view, !(current is UIScrollView) { view = current.superview }
            reference.scrollView = view as? UIScrollView
        }
    }
}
