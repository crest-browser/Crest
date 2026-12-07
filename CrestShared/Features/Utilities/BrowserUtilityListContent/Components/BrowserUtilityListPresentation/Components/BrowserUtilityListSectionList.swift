import SwiftUI

struct BrowserUtilityListSectionList: View {
    // MARK: - Static Variables

    #if os(macOS)
        /// The Mac's list already stands its rows in by the sidebar's layer
        /// inset, so a row's surface lines up with the tabs' without more.
        private static let sideInset: CGFloat = 0
        /// Uniform timeline heights matching `BrowserUtilityRunningHead` and
        /// `BrowserUtilityListRowLabel` plus `CrestSpacing.extraExtraSmall`
        /// vertical row insets on macOS.
        private static let recycledHeadingHeight: CGFloat = 38
        private static let recycledRowHeight: CGFloat = 52
        private static let recycledOverscanRows = 4
        private static let minimumRecycledPoolSize = 24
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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var displayWindow: (identity: ListViewportIdentity?, limit: Int) = (
        nil, BrowserUtilityListWindow.initialLimit
    )

    private var viewportIdentity: ListViewportIdentity {
        ListViewportIdentity(surface: surface, spaceID: assignment.spaceID)
    }

    #if os(macOS)
        private var usesRecycledScrollView: Bool {
            guard !isVoiceOverEnabled, !isSwitchControlEnabled, !dynamicTypeSize.isAccessibilitySize else {
                return false
            }
            return !sections.contains { section in
                section.hasDownloads && section.items.contains(where: \.isActivelyDownloading)
            }
        }
    #endif

    var body: some View {
        #if os(macOS)
            if usesRecycledScrollView {
                BrowserUtilityRecycledSectionList(
                    identity: viewportIdentity,
                    sections: sections,
                    assignment: assignment,
                    actions: actions,
                    dismissOnBlankSpace: dismissOnBlankSpace,
                    headingHeight: Self.recycledHeadingHeight,
                    rowHeight: Self.recycledRowHeight,
                    overscanRows: Self.recycledOverscanRows,
                    minimumPoolSize: Self.minimumRecycledPoolSize
                )
            } else {
                nativeList
            }
        #else
            nativeList
        #endif
    }

    private var nativeList: some View {
        let identity = viewportIdentity
        let currentLimit =
            displayWindow.identity == identity ? displayWindow.limit : BrowserUtilityListWindow.initialLimit
        let effectiveLimit = isVoiceOverEnabled || isSwitchControlEnabled ? Int.max : currentLimit
        let windowed = BrowserUtilityListWindow.slice(sections, limit: effectiveLimit)
        return List {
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

    struct ListViewportIdentity: Hashable {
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

#if os(macOS)
    /// Zero-teardown fixed-pool virtualized timeline for macOS Library lists.
    /// Keeps one `NSScrollView` and a compact ring of recycled row slots across
    /// `All` / `History` / `Archive` / `Downloads` switches, avoiding the
    /// ~100 ms `NSTableView` teardown/recreation cost on every surface click
    /// while rendering the full scrollable timeline immediately.
    private struct BrowserUtilityRecycledSectionList: View {
        let identity: BrowserUtilityListSectionList.ListViewportIdentity
        let sections: [BrowserUtilityListSection]
        let assignment: BrowserSpaceRuntimeAssignment
        let actions: BrowserUtilityListActions
        let dismissOnBlankSpace: (() -> Void)?
        let headingHeight: CGFloat
        let rowHeight: CGFloat
        let overscanRows: Int
        let minimumPoolSize: Int

        @State private var scrollPosition = ScrollPosition(y: 0)
        @State private var viewportState = ViewportState()

        private struct ViewportState: Equatable {
            var identity: BrowserUtilityListSectionList.ListViewportIdentity?
            var quantizedMinY: CGFloat = 0
            var viewportHeight: CGFloat = 820
        }

        private struct QuantizedGeometry: Equatable {
            let quantizedMinY: CGFloat
            let quantizedHeight: CGFloat
        }

        var body: some View {
            let timeline = BrowserUtilityListTimeline(
                sections: sections,
                headingHeight: headingHeight,
                rowHeight: rowHeight
            )
            let activeMinY = viewportState.identity == identity ? viewportState.quantizedMinY : 0
            let viewportHeight = max(viewportState.viewportHeight, rowHeight * 8)
            let visibleRows = Int(ceil(viewportHeight / rowHeight))
            let poolSize = max(minimumPoolSize, visibleRows + overscanRows * 2)
            let firstVisible = timeline.firstIndex(at: activeMinY)
            let startIndex = max(0, firstVisible - overscanRows)
            let endIndex = min(timeline.totalCount, startIndex + poolSize)

            ScrollView {
                ZStack(alignment: .topLeading) {
                    Color.clear
                        .frame(
                            maxWidth: .infinity,
                            minHeight: max(timeline.totalHeight + CrestSpacing.medium, viewportHeight)
                        )
                        .contentShape(.rect)
                        .onTapGesture {
                            dismissOnBlankSpace?()
                        }

                    ForEach(0..<poolSize, id: \.self) { slot in
                        if let flatIndex = Self.flatIndex(
                            forSlot: slot,
                            in: startIndex..<endIndex,
                            poolSize: poolSize
                        ),
                            let resolved = timeline.entry(at: flatIndex)
                        {
                            BrowserUtilityRecycledSlot(
                                resolved: resolved,
                                assignment: assignment,
                                actions: actions
                            )
                            .equatable()
                        }
                    }
                }
            }
            .scrollPosition($scrollPosition)
            .onScrollGeometryChange(for: QuantizedGeometry.self) { geometry in
                let step = rowHeight
                let minY = max(0, (geometry.visibleRect.minY / step).rounded(.down) * step)
                let height = max(step * 4, (geometry.visibleRect.height / step).rounded(.up) * step)
                return QuantizedGeometry(quantizedMinY: minY, quantizedHeight: height)
            } action: { _, next in
                let updated = ViewportState(
                    identity: identity,
                    quantizedMinY: next.quantizedMinY,
                    viewportHeight: next.quantizedHeight
                )
                if viewportState != updated {
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        viewportState = updated
                    }
                }
            }
            .onChange(of: identity) { _, nextIdentity in
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    viewportState = ViewportState(
                        identity: nextIdentity,
                        quantizedMinY: 0,
                        viewportHeight: viewportState.viewportHeight
                    )
                    scrollPosition.scrollTo(y: 0)
                }
            }
            .modifier(BrowserPlatformUtilityScrollStyle())
        }

        /// Assigns each flat index to `flatIndex % poolSize` so scrolling by
        /// one row rebinds only the single slot entering the window while every
        /// still-visible row keeps its existing slot and `Equatable` subgraph.
        private static func flatIndex(forSlot slot: Int, in range: Range<Int>, poolSize: Int) -> Int? {
            guard !range.isEmpty, poolSize > 0 else { return nil }
            let remainder = range.lowerBound % poolSize
            let offset = (slot - remainder + poolSize) % poolSize
            let candidate = range.lowerBound + offset
            return candidate < range.upperBound ? candidate : nil
        }
    }

    private struct BrowserUtilityRecycledSlot: View, @MainActor Equatable {
        let resolved: BrowserUtilityListTimeline.ResolvedEntry
        let assignment: BrowserSpaceRuntimeAssignment
        let actions: BrowserUtilityListActions

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.resolved == rhs.resolved && lhs.assignment == rhs.assignment
        }

        var body: some View {
            slotContent
                .frame(
                    maxWidth: .infinity,
                    minHeight: resolved.height,
                    maxHeight: resolved.height,
                    alignment: .leading
                )
                .offset(y: resolved.y)
        }

        @ViewBuilder
        private var slotContent: some View {
            switch resolved.entry {
            case .heading(let title, let caption):
                BrowserUtilityRunningHead(title: title, caption: caption)
                    .padding(.vertical, CrestSpacing.extraExtraSmall)
                    .padding(.horizontal, BrowserSidebarMetrics.layerInset)
            case .item(let item):
                BrowserUtilityListRow(
                    item: item,
                    assignment: assignment,
                    actions: actions
                )
                .equatable()
                .padding(.vertical, CrestSpacing.extraExtraSmall)
                .padding(.horizontal, BrowserSidebarMetrics.layerInset)
            }
        }
    }
#endif
