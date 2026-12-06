import SwiftUI

/// The Library's tiles: each day under its heading, as the rows are, with
/// its pages and files two or more to a row as the sidebar's width allows.
struct BrowserUtilityListSectionGrid: View {
    // MARK: - Static Variables

    private static let minimumTileWidth: CGFloat = 110
    private static let columnSpacing = CrestSpacing.small
    private static let rowSpacing: CGFloat = 10

    // MARK: - Variables

    let sections: [BrowserUtilityListSection]
    let assignment: BrowserSpaceRuntimeAssignment
    let actions: BrowserUtilityListActions
    let dismissOnBlankSpace: (() -> Void)?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(sections) { section in
                    BrowserUtilityRunningHead(
                        title: section.title, caption: section.caption,
                        leadingInset: BrowserSidebarMetrics.containerPadding)
                    LazyVGrid(columns: columns, alignment: .leading, spacing: Self.rowSpacing) {
                        ForEach(section.items) { item in
                            BrowserUtilityGridTile(item: item, assignment: assignment, actions: actions)
                        }
                    }
                    .padding(.top, CrestSpacing.extraSmall)
                    .padding(.bottom, CrestSpacing.extraSmall)
                }
            }
            .padding(.horizontal, CrestSpacing.small)
            .padding(.bottom, CrestSpacing.medium)
        }
        .modifier(BrowserPlatformUtilityScrollStyle())
        .background {
            Color.clear
                .contentShape(.rect)
                .onTapGesture {
                    dismissOnBlankSpace?()
                }
        }
    }

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: Self.minimumTileWidth), spacing: Self.columnSpacing, alignment: .top)]
    }
}
