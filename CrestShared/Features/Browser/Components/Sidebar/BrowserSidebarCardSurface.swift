import SwiftUI

/// The card a floating sidebar stands on: `backdrop` behind it, a rounded
/// edge with a hairline border where it `showsBorder`, and the floating
/// shadow when it `showsShadow`.
/// A docked sidebar wears none of it but keeps the same clip at no radius, so
/// the native Space pager under it is never rebuilt as the sidebar changes
/// between docked and floating.
struct BrowserSidebarCardSurface<Backdrop: View>: ViewModifier {
    // MARK: - Variables

    let isFloating: Bool
    let showsShadow: Bool
    /// Whether a hairline in the window's ink rims the card. Cards laid side
    /// by side on a Space's colour, as the Space manager lays them, stand
    /// without it, where a light rim would ring a dark card.
    let showsBorder: Bool
    let backdrop: Backdrop

    private var shape: RoundedRectangle {
        RoundedRectangle(
            cornerRadius: isFloating ? BrowserSidebarPresentation.floatingCardCornerRadius : 0, style: .continuous)
    }

    /// How far inside the card's edge the shape casting its shadow stops, so
    /// the window's colour behind the card never shows through the softened
    /// pixels along its rounded corners.
    private static var shadowBackingInset: CGFloat { 1 }

    private static var shadowBackingColor: Color {
        #if os(macOS)
            CrestColor.windowBackground
        #else
            Color(uiColor: .secondarySystemBackground)
        #endif
    }

    // MARK: - Initializers

    init(
        isFloating: Bool = true, showsShadow: Bool, showsBorder: Bool = true, @ViewBuilder backdrop: () -> Backdrop
    ) {
        self.isFloating = isFloating
        self.showsShadow = showsShadow
        self.showsBorder = showsBorder
        self.backdrop = backdrop()
    }

    // MARK: - Actions - Presentation

    func body(content: Content) -> some View {
        content
            .background {
                if isFloating { backdrop }
            }
            // A docked sidebar's list runs on under the bottom safe area, into
            // the display's corner, as the page beside it does; a floating
            // card clips directly to its rounded shape without an offscreen
            // compositingGroup pass. Keeping one structural clip identity avoids
            // tearing down the native Space pager when toggling docked/floating.
            #if os(macOS)
                .clipShape(shape)
            #else
                .mask {
                    shape.ignoresSafeArea(.container, edges: isFloating ? [] : .bottom)
                }
            #endif
            .background {
                if isFloating, showsShadow {
                    shape
                        .inset(by: Self.shadowBackingInset)
                        .fill(Self.shadowBackingColor)
                        .crestElevation(.floatingSidebar, scale: 1)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                if isFloating, showsBorder {
                    shape
                        .strokeBorder(
                            .primary.opacity(BrowserRootMetrics.floatingSidebarBorderOpacity),
                            lineWidth: BrowserRootMetrics.floatingSidebarBorderWidth
                        )
                        .allowsHitTesting(false)
                }
            }
            .contentShape(.interaction, shape)
    }
}
