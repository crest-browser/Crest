import SwiftUI

struct MobileBrowserCommandPaletteLayer: View {
    let mode: BrowserCommandPaletteMode?
    let browser: BrowserStore
    let space: SpaceModel?
    let selectedTabID: UUID?
    let pageID: UUID?
    let didCommit: () -> Void
    let commands: BrowserCommandPaletteCommandRegistry
    let isSourceAvailable: (BrowserTabRuntimeAssignment) -> Bool
    let dismiss: () -> Void
    let morphNamespace: Namespace.ID
    let overlayContentInsets: EdgeInsets

    var body: some View {
        if let mode, let sourceAssignment,
            isSourceAvailable(sourceAssignment)
        {
            BrowserCommandPalette(
                browser: browser,
                space: space,
                selectedTabID: selectedTabID,
                initialQuery: mode.initialQuery,
                commands: commands,
                surface: mode.surface,
                pageID: pageID,
                didCommit: didCommit,
                isSourceAvailable: isSourceAvailable,
                dismiss: dismiss,
                morphNamespace: morphNamespace,
                overlayContentInsets: overlayContentInsets
            )
            .id(
                BrowserCommandPalettePresentationIdentity(
                    mode: mode,
                    space: space,
                    source: sourceAssignment
                )
            )
            .transition(.browserCommandPaletteOverlay)
            .zIndex(MobileBrowserRootLayout.paletteLayer)
        }
    }

    private var sourceAssignment: BrowserTabRuntimeAssignment? {
        guard let space, let selectedTabID else { return nil }
        return BrowserTabRuntimeAssignment(tabID: selectedTabID, spaceID: space.id, profileID: space.profileID)
    }
}
