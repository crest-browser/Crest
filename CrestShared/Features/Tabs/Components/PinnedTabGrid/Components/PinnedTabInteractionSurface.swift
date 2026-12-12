import SwiftUI

struct PinnedTabInteractionSurface: ViewModifier {
    // MARK: - Variables

    let tabID: UUID
    /// The colors the pin's favicon is seen in, once read from its image.
    let palette: BrowserFaviconPalette?
    let siteTheme: BrowserTabIconAccent?
    /// Whether the tile draws the selection itself.
    let isSelected: Bool
    let isHovering: Bool
    var isMultiSelected = false
    var branding: SpaceBranding? = nil
    /// The tab's page, whose statuses dress the tile while they last.
    var statusSource: BrowserTabStatusSource? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.sidebarSpacePresentation) private var presentation
    @Environment(\.browserPinnedTileZoom) private var zoom

    // MARK: - Body

    func body(content: Content) -> some View {
        let surface = BrowserTabAppearanceSurface(
            appearance: appearance,
            accent: resolvedAccent,
            isPinned: true, isSelected: isSelected, isHovering: isHovering,
            selectionEmphasis: isMultiSelected)
        let tile =
            content
            .background {
                BrowserTabStatusSurfaces(
                    tab: statusSource,
                    style: BrowserTabStatusSurfaceStyle(
                        accent: selectionAccent, cornerRadius: BrowserSidebarMetrics.layerCornerRadius(),
                        barOpacity: CrestOpacity.prominentStatusSurface)
                )
            }
            .background { BrowserSidebarTileUnderlay(tabID: tabID, accent: resolvedAccent) }
        Group {
            if let zoom {
                tile.background {
                    Color.clear.modifier(surface)
                        .matchedTransitionSource(id: zoom.id, in: zoom.namespace)
                }
            } else {
                tile.modifier(surface)
            }
        }
        .animation(CrestMotion.palette.unlessReducingMotion(reduceMotion), value: resolvedAccent)
    }

    // MARK: - Actions - Accent

    private var accent: BrowserTabIconAccent? {
        siteTheme?.preferring(extracted: palette?.primary.iconAccent) ?? palette?.primary.iconAccent
    }

    private var resolvedAccent: Color {
        appearance.usesWebsitePinColor ? (accent?.color ?? selectionAccent) : selectionAccent
    }

    private var selectionAccent: Color {
        (appearance.color ?? (presentation?.branding ?? branding)?.primaryColor ?? SpaceBranding.fallbackColor).color
    }

    private var appearance: BrowserTabAppearance { BrowserDeviceAppearanceStore.shared.tabs }
}
