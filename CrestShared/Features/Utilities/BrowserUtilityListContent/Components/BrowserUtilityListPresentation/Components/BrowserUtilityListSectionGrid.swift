import SwiftUI

/// The Library's tiles: each day under its heading, as the rows are, with
/// its pages and files two or more to a row as the sidebar's width allows.
struct BrowserUtilityListSectionGrid: View {
    // MARK: - Static Variables

    private static let minimumTileWidth: CGFloat = 110
    private static let columnSpacing = CrestSpacing.small
    private static let rowSpacing: CGFloat = 10

    // MARK: - Variables

    let surface: BrowserUtilitySurface
    let sections: [BrowserUtilityListSection]
    let assignment: BrowserSpaceRuntimeAssignment
    let actions: BrowserUtilityListActions
    let dismissOnBlankSpace: (() -> Void)?

    @State private var topItem: BrowserUtilityListItemID?

    private var viewportIdentity: GridViewportIdentity {
        GridViewportIdentity(surface: surface, spaceID: assignment.spaceID)
    }

    var body: some View {
        let identity = viewportIdentity
        ScrollView {
            LazyVGrid(columns: columns, alignment: .leading, spacing: Self.rowSpacing) {
                ForEach(sections) { section in
                    Section {
                        ForEach(section.items) { item in
                            BrowserUtilityGridTile(item: item, assignment: assignment, actions: actions)
                        }
                    } header: {
                        BrowserUtilityRunningHead(
                            title: section.title, caption: section.caption,
                            leadingInset: BrowserSidebarMetrics.containerPadding)
                    }
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, CrestSpacing.small)
            .padding(.bottom, CrestSpacing.medium)
        }
        .scrollPosition(id: $topItem, anchor: .top)
        .modifier(BrowserPlatformUtilityScrollStyle())
        .id(identity)
        .background {
            Color.clear
                .contentShape(.rect)
                .onTapGesture {
                    dismissOnBlankSpace?()
                }
        }
    }

    private struct GridViewportIdentity: Hashable {
        let surface: BrowserUtilitySurface
        let spaceID: UUID
    }

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: Self.minimumTileWidth), spacing: Self.columnSpacing, alignment: .top)]
    }
}
