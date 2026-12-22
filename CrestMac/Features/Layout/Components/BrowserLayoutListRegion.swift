import SwiftUI

/// The region a button's list opens over, and the button in it, which is
/// all the core places the list by.
struct BrowserLayoutListRegion: Equatable {
    // MARK: - Variables

    /// The button's frame in the region, and how it stands there.
    let control: CGRect
    let form: BrowserLayoutPieceForm
    /// The region's frame in the window.
    let frame: CGRect

    var size: CGSize { frame.size }

    /// What the core places a list the button opens by.
    var facts: LayoutButtonListFacts {
        LayoutButtonListFacts(
            control: LayoutFrame(control), form: form.layoutForm, inBar: form.standsInBar, width: size.width,
            height: size.height,
            // Against the window's leading edge, a rail's list opens away
            // from it.
            opensTrailing: frame.minX < size.width)
    }

    // MARK: - Initializers

    /// The region `proxy` measures, which holds the button at `control`,
    /// standing in `form`.
    init(control: CGRect, form: BrowserLayoutPieceForm, in proxy: GeometryProxy) {
        self.control = control
        self.form = form
        frame = proxy.frame(in: .global)
    }

    /// The region `proxy` measures, which holds the button that opened
    /// `presentation`'s list.
    @MainActor init(of presentation: BrowserLayoutPlatePresentation, in proxy: GeometryProxy) {
        let region = proxy.frame(in: .global)
        self.init(
            control: presentation.controlFrame.offsetBy(dx: -region.minX, dy: -region.minY), form: presentation.form,
            in: proxy)
    }
}
