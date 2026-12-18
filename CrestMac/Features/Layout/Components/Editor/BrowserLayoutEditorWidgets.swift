import SwiftUI

/// The Widgets piece down a wide side in the layout editor: the sidebar's
/// widget deck as the window draws it, holding what it shows now. While it
/// shows nothing, the editor draws a Now Playing card in its place, dimmed,
/// and says that the piece shows only while it has something.
struct BrowserLayoutEditorWidgets: View {
    // MARK: - Static Variables

    /// The card the editor draws while no widget has anything to show.
    static let sample = BrowserSidebarWidgetInstance(
        id: BrowserSidebarWidgetID(kindID: .nowPlaying, instanceID: "layout-editor-sample"),
        orderingOrdinal: 0,
        presentation: .nowPlaying(
            BrowserMediaSessionSnapshot(
                id: BrowserMediaSessionID(tabID: sampleTab.tabID, documentIdentifier: "layout-editor-sample"),
                owner: sampleTab,
                ownerTitle: String(localized: "Focus playlist"),
                title: String(localized: "Deep Work, Side A"),
                artist: String(localized: "Lo-fi Radio"),
                album: nil,
                artworkData: nil,
                playbackState: .playing,
                isAudible: true,
                isMuted: false,
                availableActions: [.pause, .previousTrack, .nextTrack],
                orderingOrdinal: 0)),
        availableActions: [.activateOwner, .dismissMediaSession, .toggleMute, .pause, .previousTrack, .nextTrack])
    private static let sampleTab = BrowserTabRuntimeAssignment(tabID: UUID(), spaceID: UUID(), profileID: UUID())
    /// How much of the sample shows through.
    private static let sampleOpacity = 0.55

    // MARK: - Variables

    let tabs: BrowserSidebarWidgetTabs

    @Environment(\.browserSidebarWidgetRuntime) private var runtime

    private var live: [BrowserSidebarWidgetInstance] {
        runtime?.instances(capabilities: BrowserSidebarWidgetTabs.capabilities) ?? []
    }

    // MARK: - Actions - Presentation

    var body: some View {
        let live = live
        let shown = live.isEmpty ? [Self.sample] : live
        BrowserSidebarWidgetDeck(
            instances: shown,
            selectedInstanceID: live.isEmpty ? Self.sample.id : runtime?.carouselSelection ?? shown.first?.id,
            perform: { _, _ in },
            activateMediaSession: { _ in },
            ownerFaviconData: tabs.faviconData,
            cycle: { _ in }
        )
        .opacity(live.isEmpty ? Self.sampleOpacity : 1)
        .overlay {
            if live.isEmpty {
                Text("Shows while it has something")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CrestBrandPalette.ink)
                    .padding(.horizontal, 10)
                    .frame(height: 22)
                    .background { Capsule().fill(CrestBrandPalette.paper) }
                    .crestElevation(.control)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(LayoutPieceKind.widgets.title))
    }
}
