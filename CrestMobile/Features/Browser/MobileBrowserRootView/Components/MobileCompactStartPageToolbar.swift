import SwiftUI

struct MobileCompactStartPageToolbar: View {
    let showTabViewer: () -> Void

    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        HStack {
            if !swapsForLeftHand { Spacer() }

            GlassEffectContainer(spacing: 0) {
                MobileCompactIconButton(
                    title: "Tabs",
                    systemImage: "square.on.square",
                    action: showTabViewer
                )
                .accessibilityIdentifier(BrowserMobileAccessibilityID.tabViewerButton)
            }

            if swapsForLeftHand { Spacer() }
        }
        .padding(
            .horizontal,
            MobileBrowserChromeLayout.compactToolbarHorizontalPadding
        )
        .padding(
            .vertical,
            MobileBrowserChromeLayout.compactToolbarVerticalPadding
        )
    }

    /// Whether Left-handed layout puts Tabs on the left, as the page's bar
    /// does.
    private var swapsForLeftHand: Bool {
        BrowserLeftHandedArea.pageBar.isSwapped(in: layoutDirection)
    }
}

#if DEBUG
    #Preview("Component") {
        MobileCompactStartPageToolbar(showTabViewer: {}).frame(width: 390).padding()
    }
#endif
