import SwiftUI

struct MobileCompactStartPageToolbar: View {
    // MARK: - Variables

    let showTabViewer: () -> Void

    @Environment(\.layoutDirection) private var layoutDirection

    // MARK: - Actions - Drawing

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
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: MobileBrowserDetailView.TabsButtonFrame.self, value: proxy.frame(in: .global))
                    }
                }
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
