import SwiftUI

extension EnvironmentValues {
    @Entry var folderPreviewShowsHighlight = false
    @Entry var folderUsesContrastingForeground = false
    @Entry var folderBackgroundColor: BrandColor? = nil
}

extension SpaceTextColorMode {
    /// The scheme a Space's text keeps whatever lies under it, over content
    /// in `scheme`, or nil when it is worked out from the colors.
    fileprivate func keptScheme(over scheme: ColorScheme) -> ColorScheme? {
        switch kind {
        case .automatic: nil
        case .light: .dark
        case .dark: .light
        case .system: scheme
        }
    }
}

extension SpaceBranding {
    /// The text color mode a folder in this look draws with now: a dimmed
    /// look works its text out from its colors. It tracks whether the windows
    /// dim Space colors, not how far.
    @MainActor
    var shownTextColorMode: SpaceTextColorMode {
        BrowserDeviceAppearanceStore.shared.dimsSpaceColors ? .automatic : textColorMode
    }
}

/// Shared by live folder groups and the inline settings preview.
struct BrowserFolderHighlightSurface: ViewModifier {
    let color: BrandColor
    let intensity: Double
    var textColorMode: SpaceTextColorMode = .automatic
    var showsFill = true
    var showsBorders = true
    /// How many folders hold this one. Each steps the surface in by the
    /// container padding and rounds it one padding tighter, concentric with
    /// the folder around it.
    var depth = 0
    /// Whether the surface steps itself in from the sidebar's edges by its
    /// depth, or fills content that already stands in place.
    var insetsSurface = true
    var isSelected = false
    var emphasisOpacity: Double = 0
    /// How far the surface reaches past its content at each edge, as it
    /// does over the room its content makes for a chip carried into it.
    var outset = EdgeInsets()
    /// The surface's corners, where it stands outside the sidebar's nesting,
    /// as a bar's band does; nil rounds it for its depth.
    var cornerRadius: CGFloat?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.deviceColorScheme) private var deviceColorScheme
    @Environment(\.folderBackgroundColor) private var parentBackgroundColor
    @Environment(\.browserSidebarSelectionGlide) private var selectionGlide

    private var foregroundScheme: ColorScheme {
        if let kept = textColorMode.keptScheme(over: colorScheme) { return kept }
        guard showsFill, intensity > 0 else { return colorScheme }
        return compositedColor.readableTone.colorScheme
    }

    private var compositedColor: BrandColor {
        // The tint lies over the material, which reads in its material color.
        let surfaceScheme = SurfaceTone.shownScheme(over: colorScheme, window: deviceColorScheme)
        let channel = surfaceScheme == .dark ? 0.0 : 1.0
        return color.composited(
            opacity: fillOpacity,
            over: parentBackgroundColor ?? BrandColor(red: channel, green: channel, blue: channel))
    }

    private var fillOpacity: Double {
        let strength = intensity.isFinite ? min(max(intensity, 0), 1) : 0
        let baseline = reduceTransparency ? 0.28 : CrestOpacity.folderWash
        return baseline + (1 - baseline) * strength
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(
            cornerRadius: cornerRadius ?? BrowserSidebarMetrics.layerCornerRadius(depth: depth), style: .continuous)
    }

    func body(content: Content) -> some View {
        content
            .background {
                if showsFill {
                    CrestSurfaceLayer(shape: shape, tint: color.color.opacity(fillOpacity))
                        .overlay {
                            if emphasisOpacity > 0 { shape.fill(.primary.opacity(emphasisOpacity)) }
                        }
                        .overlay {
                            if isSelected { shape.fill(CrestColor.hover) }
                        }
                        .overlay {
                            if let selectionGlide {
                                BrowserSidebarSelectionGlideSlice(glide: selectionGlide).clipShape(shape)
                            }
                        }
                        .overlay {
                            if showsBorders {
                                shape.strokeBorder(color.color.opacity(CrestOpacity.folderBorder), lineWidth: 1)
                            }
                        }
                        .padding(.leading, insetsSurface ? BrowserFolderLayout.surfaceLeadingInset(depth: depth) : 0)
                        .padding(.trailing, insetsSurface ? BrowserSidebarMetrics.layerInset : 0)
                        .padding(
                            EdgeInsets(
                                top: -outset.top, leading: -outset.leading, bottom: -outset.bottom,
                                trailing: -outset.trailing)
                        )
                        .allowsHitTesting(false)
                }
            }
            .environment(\.colorScheme, foregroundScheme)
            .environment(\.folderUsesContrastingForeground, textColorMode != .automatic || showsFill)
            .environment(\.folderBackgroundColor, showsFill ? compositedColor : parentBackgroundColor)
    }
}
