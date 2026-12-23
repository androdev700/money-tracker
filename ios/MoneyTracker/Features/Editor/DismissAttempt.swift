import SwiftUI

extension View {
    /// Keeps a sheet from being swiped away while `isBlocked`, and says when that was tried, which SwiftUI doesn't.
    func swipeToDismissBlocked(_ isBlocked: Bool, onAttempt: @escaping () -> Void) -> some View {
        interactiveDismissDisabled(isBlocked).background { DismissAttemptReader(onAttempt: onAttempt) }
    }
}

private struct DismissAttemptReader: UIViewControllerRepresentable {
    let onAttempt: () -> Void

    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) { controller.listener.onAttempt = onAttempt }

    final class Controller: UIViewController {
        let listener = Listener()

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            var top: UIViewController = self
            while let parent = top.parent { top = parent }
            guard let presentation = top.presentationController, presentation.delegate !== listener else { return }
            listener.original = presentation.delegate
            presentation.delegate = listener
        }
    }

    /// Stands in front of SwiftUI's own delegate and passes everything on to it.
    final class Listener: NSObject, UIAdaptivePresentationControllerDelegate {
        var onAttempt = {}
        nonisolated(unsafe) weak var original: (any UIAdaptivePresentationControllerDelegate)?

        func presentationControllerDidAttemptToDismiss(_ controller: UIPresentationController) {
            original?.presentationControllerDidAttemptToDismiss?(controller)
            onAttempt()
        }

        override nonisolated func responds(to selector: Selector!) -> Bool {
            super.responds(to: selector) || original?.responds(to: selector) == true
        }

        override nonisolated func forwardingTarget(for selector: Selector!) -> Any? { original }
    }
}
