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

    let sections: [BrowserUtilityListSection]
    let assignment: BrowserSpaceRuntimeAssignment
    let actions: BrowserUtilityListActions
    let dismissOnBlankSpace: (() -> Void)?

    var body: some View {
        List {
            ForEach(sections) { section in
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
                        )
                    }
                }
                .listSectionSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .modifier(BrowserPlatformUtilityScrollStyle())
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
