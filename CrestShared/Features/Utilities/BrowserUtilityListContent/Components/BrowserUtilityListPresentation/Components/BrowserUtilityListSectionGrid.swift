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

    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverEnabled
    @Environment(\.accessibilitySwitchControlEnabled) private var isSwitchControlEnabled
    @State private var displayWindow: (identity: GridViewportIdentity?, limit: Int) = (
        nil, BrowserUtilityListWindow.initialLimit
    )

    private var viewportIdentity: GridViewportIdentity {
        GridViewportIdentity(surface: surface, spaceID: assignment.spaceID)
    }

    var body: some View {
        let identity = viewportIdentity
        let currentLimit =
            displayWindow.identity == identity ? displayWindow.limit : BrowserUtilityListWindow.initialLimit
        let effectiveLimit = isVoiceOverEnabled || isSwitchControlEnabled ? Int.max : currentLimit
        let windowed = BrowserUtilityListWindow.slice(sections, limit: effectiveLimit)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(windowed.sections) { section in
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
                if windowed.hasMore {
                    Color.clear
                        .frame(height: 1)
                        .accessibilityHidden(true)
                        .onAppear {
                            var transaction = Transaction()
                            transaction.disablesAnimations = true
                            withTransaction(transaction) {
                                let base =
                                    displayWindow.identity == identity
                                    ? displayWindow.limit : BrowserUtilityListWindow.initialLimit
                                displayWindow = (identity, base + BrowserUtilityListWindow.pageSize)
                            }
                        }
                }
            }
            .padding(.horizontal, CrestSpacing.small)
            .padding(.bottom, CrestSpacing.medium)
        }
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
