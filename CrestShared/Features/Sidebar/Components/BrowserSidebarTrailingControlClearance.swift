import SwiftUI

/// A tab or folder title keeps its full width as the pointer arrives. Fade
/// only the end under the controls so the icon and text stay in place. The
/// address field fades its start the same way, under buttons it holds there.
struct BrowserSidebarTrailingControlClearance: ViewModifier {
    // MARK: - Static Variables

    /// How far the title fades before it reaches the button.
    private static let fadeWidth: CGFloat = 12
    /// How far past the row's edges the mask reaches, so it clips nothing
    /// that overhangs them.
    private static let overflow: CGFloat = 12

    // MARK: - Variables

    /// The button's width at the row's trailing edge.
    let width: CGFloat
    let isActive: Bool
    /// The buttons' width at the row's leading edge, or none.
    var leadingWidth: CGFloat = 0

    // MARK: - Actions - Drawing

    func body(content: Content) -> some View {
        content.mask {
            Group {
                if isActive {
                    HStack(spacing: 0) {
                        if leadingWidth > 0 {
                            Color.clear.frame(width: leadingWidth)
                            LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                                .frame(width: Self.fadeWidth)
                                .flipsForRightToLeftLayoutDirection(true)
                        }
                        Rectangle()
                        if width > 0 {
                            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                                .frame(width: Self.fadeWidth)
                                .flipsForRightToLeftLayoutDirection(true)
                            Color.clear.frame(width: width)
                        }
                    }
                    // Back to the row's own edges, where the buttons stand.
                    .padding(.leading, leadingWidth > 0 ? Self.overflow : 0)
                    .padding(.trailing, width > 0 || leadingWidth == 0 ? Self.overflow : 0)
                } else {
                    Rectangle()
                }
            }
            .padding(-Self.overflow)
        }
    }
}
