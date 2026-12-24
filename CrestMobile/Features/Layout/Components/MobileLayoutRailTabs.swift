import SwiftUI

/// The tabs of a Space down a rail, as icons, which scroll past the room they
/// have and keep the shown one in view.
struct MobileLayoutRailTabs: View {
    // MARK: - Static Variables

    private static let spacing: CGFloat = 4

    // MARK: - Variables

    let context: MobileLayoutPieceContext

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let list = context.shownSpace.flatMap(context.list(of:)) {
            let rows = list.space.sidebar.section(.saved).rows + list.space.sidebar.section(.current).rows
            let shownRowID = context.shownRow(of: rows, in: list.space)?.id
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing: Self.spacing) {
                        ForEach(rows) { row in
                            MobileLayoutTabChip(row: row, list: list, look: .icon, context: context)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CrestSpacing.extraSmall)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .modifier(BrowserLayoutStripEnds(isAcross: false))
                .task(id: shownRowID) {
                    guard let shownRowID else { return }
                    withAnimation(CrestMotion.scrollAlignment.unlessReducingMotion(reduceMotion)) {
                        reader.scrollTo(shownRowID)
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Open tabs")
        }
    }
}
