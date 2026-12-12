import SwiftUI

/// Where a pinned tile shows a selection that moves past it or onto it: over
/// the tile's resting surface and under its icon, which stays as it is.
/// Nothing shows at rest. The Mac's list draws there as the selection moves,
/// and elsewhere the tile shows its slice of the glide.
struct BrowserSidebarTileUnderlay: View {
    // MARK: - Variables

    let tabID: UUID
    /// What the tile wears when it is selected.
    let accent: Color

    #if os(macOS)
        @Environment(\.browserSidebarSelectionStage) private var selectionStage
    #else
        @Environment(\.browserSidebarSelectionGlide) private var selectionGlide
    #endif

    // MARK: - Body

    var body: some View {
        #if os(macOS)
            if let selectionStage {
                Host(tabID: tabID, accent: accent, stage: selectionStage)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        #else
            if let selectionGlide {
                BrowserPinnedTileGlideSlice(
                    glide: selectionGlide, tabID: tabID, accent: accent,
                    cornerRadius: BrowserSidebarMetrics.layerCornerRadius())
            }
        #endif
    }
}

#if os(macOS)
    extension BrowserSidebarTileUnderlay {
        // MARK: - Types

        /// The tile's shape, to which its list clips what it draws here.
        final class PlatformView: NSView {
            // MARK: - Variables

            /// What the tile wears when it is selected.
            var accent: Color

            override var isFlipped: Bool { true }

            // MARK: - Initializers

            init(accent: Color) {
                self.accent = accent
                super.init(frame: .zero)
                wantsLayer = true
                clipsToBounds = true
                layer?.cornerCurve = .continuous
            }

            @available(*, unavailable)
            required init?(coder: NSCoder) {
                fatalError("init(coder:) has not been implemented")
            }

            // MARK: - Actions - Input

            override func hitTest(_ point: NSPoint) -> NSView? { nil }
        }

        private struct Host: NSViewRepresentable {
            let tabID: UUID
            let accent: Color
            let stage: BrowserSidebarSelectionStage

            func makeNSView(context: Context) -> PlatformView { PlatformView(accent: accent) }

            func updateNSView(_ view: PlatformView, context: Context) {
                view.accent = accent
                stage.recordTile(view, of: tabID)
            }
        }
    }
#endif
