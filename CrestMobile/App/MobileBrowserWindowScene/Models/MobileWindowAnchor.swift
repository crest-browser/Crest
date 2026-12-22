import SwiftUI
import UIKit

/// Finds the window a scene's pages and views are shown in. Every window of
/// the app can be key in its own scene, so what one of them asks for names
/// its own window rather than looking for the key one.
@MainActor
final class MobileWindowAnchor {
    // MARK: - Types

    /// Puts an anchor in the window this view is shown in.
    struct Marker: UIViewRepresentable {
        let anchor: MobileWindowAnchor

        func makeUIView(context: Context) -> UIView {
            let view = UIView()
            view.isUserInteractionEnabled = false
            view.isAccessibilityElement = false
            anchor.view = view
            return view
        }

        func updateUIView(_ uiView: UIView, context: Context) {
            anchor.view = uiView
        }
    }

    // MARK: - Variables

    /// A view in the window, which `Marker` puts there.
    private weak var view: UIView?

    var window: UIWindow? { view?.window }

    // MARK: - Actions - Keyboard

    /// Puts away the keyboard of whatever holds it in the window.
    func putKeyboardAway() {
        window?.endEditing(true)
    }
}

extension EnvironmentValues {
    /// The window this view's scene is shown in, where there is one.
    @Entry var mobileWindowAnchor: MobileWindowAnchor?
}
