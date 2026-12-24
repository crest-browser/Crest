import SwiftUI

/// Lines of a side of a wide window's layout, one under another: rows of
/// buttons, and pieces that have a line to themselves.
struct MobileLayoutSideLines: View {
    // MARK: - Static Variables

    /// How far a side's lines stand off its edges, how far apart they stand,
    /// and how far apart the buttons of one are.
    static let inset: CGFloat = 10
    static let lineSpacing: CGFloat = 8
    static let spacing: CGFloat = 4

    // MARK: - Variables

    let items: [LayoutItem]
    let isRail: Bool
    /// The room the window's own buttons take beside the first line.
    var firstLineInset: CGFloat = 0
    var wearsGlass = false
    let context: MobileLayoutPieceContext

    var body: some View {
        VStack(spacing: isRail ? Self.spacing : Self.lineSpacing) {
            ForEach(Array(items.enumerated()), id: \.element.lineID) { index, item in
                MobileLayoutSideLine(item: item, isRail: isRail, wearsGlass: wearsGlass, context: context)
                    .padding(context.windowButtonsSide, index == 0 ? firstLineInset : 0)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
