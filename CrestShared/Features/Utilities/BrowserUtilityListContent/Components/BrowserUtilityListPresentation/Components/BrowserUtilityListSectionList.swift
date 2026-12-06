import SwiftUI

struct BrowserUtilityListSectionList: View {
    // MARK: - Static Variables

    #if os(macOS)
        /// The Mac's list already stands its rows in by the sidebar's layer
        /// inset, so a row's surface lines up with the tabs' without more.
        private static let sideInset: CGFloat = 0
    #else
        private static let sideInset = CrestSpacing.small
    #endif

    // MARK: - Variables

    let surface: BrowserUtilitySurface
    let sections: [BrowserUtilityListSection]
    let assignment: BrowserSpaceRuntimeAssignment
    let actions: BrowserUtilityListActions
    let dismissOnBlankSpace: (() -> Void)?

    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverEnabled
    @Environment(\.accessibilitySwitchControlEnabled) private var isSwitchControlEnabled
    @State private var displayWindow: (identity: ListViewportIdentity?, limit: Int) = (
        nil, BrowserUtilityListWindow.initialLimit
    )

    private var viewportIdentity: ListViewportIdentity {
        ListViewportIdentity(surface: surface, spaceID: assignment.spaceID)
    }

    var body: some View {
        let identity = viewportIdentity
        let currentLimit =
            displayWindow.identity == identity ? displayWindow.limit : BrowserUtilityListWindow.initialLimit
        let effectiveLimit = isVoiceOverEnabled || isSwitchControlEnabled ? Int.max : currentLimit
        let windowed = BrowserUtilityListWindow.slice(sections, limit: effectiveLimit)
        List {
            ForEach(windowed.sections) { section in
                Section {
                    // The day's heading is a row of its own rather than the
                    // section's header, so it keeps the rows' insets instead
                    // of a header band and rule across the whole list.
                    placed(BrowserUtilityRunningHead(title: section.title, caption: section.caption))
                    ForEach(section.items) { item in
                        placed(
                            BrowserUtilityListRow(
                                item: item,
                                assignment: assignment,
                                actions: actions
                            )
                            .equatable()
                        )
                    }
                }
                .listSectionSeparator(.hidden)
            }
            if windowed.hasMore {
                placed(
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
                )
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .modifier(BrowserPlatformUtilityScrollStyle())
        // Resetting the List identity per surface avoids an O(N) NSTableView
        // Myers diff across thousands of rows when swapping All <-> History,
        // and reconnects the overlay scroller probe to the fresh scroll view.
        .id(identity)
        .background {
            Color.clear
                .contentShape(.rect)
                .onTapGesture {
                    dismissOnBlankSpace?()
                }
        }
        // Preserve native row-height estimates on macOS for long history lists.
        #if !os(macOS)
            .environment(\.defaultMinListRowHeight, 1)
        #endif
    }

    private struct ListViewportIdentity: Hashable {
        let surface: BrowserUtilitySurface
        let spaceID: UUID
    }

    /// `row` where a row of the list sits: inset from the list's edges, on no
    /// background or separator of the list's own.
    private func placed(_ row: some View) -> some View {
        row
            .listRowInsets(
                EdgeInsets(
                    top: CrestSpacing.extraExtraSmall,
                    leading: Self.sideInset,
                    bottom: CrestSpacing.extraExtraSmall,
                    trailing: Self.sideInset
                )
            )
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}
