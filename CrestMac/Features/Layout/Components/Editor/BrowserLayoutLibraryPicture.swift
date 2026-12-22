import SwiftUI

/// The Library button as the layout editor shows it: the sidebar's own
/// button, with the pile of new files and the badge that counts them, as
/// its corner lays them over it, standing still.
struct BrowserLayoutLibraryPicture: View {
    // MARK: - Variables

    let context: BrowserLayoutPieceContext
    /// The size the button stands at where it is placed.
    let controlSize: CGSize

    @Environment(\.layoutDirection) private var layoutDirection
    /// A list of downloads of the picture's own, which never opens, so the
    /// window's Library is left alone.
    @State private var quietFlyout = BrowserSidebarLibraryFlyoutPresentation()

    // MARK: - Actions - Presentation

    var body: some View {
        BrowserSidebarLibraryButton(context: context.sidebar, flyout: quietFlyout)
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle(controlSize: controlSize))
            .overlayPreferenceValue(BrowserSidebarLibraryFlyout.CornerAnchor.self) { corner in
                if let corner {
                    GeometryReader { proxy in
                        BrowserSidebarLibraryCornerLayer(
                            context: context.sidebar,
                            region: BrowserLayoutListRegion(
                                control: proxy[corner.bounds], form: corner.form, in: proxy, reading: layoutDirection),
                            presentation: quietFlyout)
                    }
                }
            }
            .allowsHitTesting(false)
    }
}
