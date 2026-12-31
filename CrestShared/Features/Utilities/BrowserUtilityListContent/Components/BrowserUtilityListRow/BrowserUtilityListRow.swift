import SwiftUI

struct BrowserUtilityListRow: View {
    let item: BrowserUtilityListItem
    let assignment: BrowserSpaceRuntimeAssignment
    let actions: BrowserUtilityListActions

    @Environment(\.libraryDownloadSource) private var downloads
    @Environment(\.browserFavicons) private var favicons

    var body: some View {
        // List can gather row identities without resolving every row's branch.
        // Archive and history rows share one structural view tree so recycling
        // or switching All <-> History <-> Archive updates labels in place
        // without tearing down and recreating 24 row subtrees.
        VStack(alignment: .leading, spacing: 0) {
            if case .download(let entry) = item, let row = downloads?.downloadRow(entry.id) {
                BrowserUtilityDownloadRow(
                    item: item,
                    row: row,
                    assignment: assignment,
                    actions: actions
                )
                .modifier(BrowserLibraryRowMenu(item: item))
            } else if let page {
                pageRow(for: page)
            }
        }
        .crestHoverSurface(
            cornerRadius: BrowserSidebarMetrics.layerCornerRadius()
        )
    }

    private struct Page {
        let title: String
        let subtitle: Text
        let favicon: BrowserTabFaviconSubject
        let trailingSymbol: String
        let trailingStyle: AnyShapeStyle
        let accessibilityLabel: String
        let accessibilityID: String
        let activate: () -> Void
    }

    private var page: Page? {
        switch item {
        case .archive(let row):
            let tab = row.archivedTab.tab
            return Page(
                title: tab.shownTitle,
                subtitle: archiveSubtitle(row),
                favicon: BrowserTabFaviconSubject(tab: tab, image: favicons?.icon(of: row.id)),
                trailingSymbol: row.trailingSymbol,
                trailingStyle: AnyShapeStyle(.secondary),
                accessibilityLabel: row.accessibilityLabel,
                accessibilityID: BrowserTabAccessibilityID.archivedRow(row.id),
                activate: { actions.restoreArchivedTab(row.id, assignment) })
        case .history(let row):
            return Page(
                title: row.title,
                subtitle: Text(verbatim: row.subtitle),
                favicon: BrowserTabFaviconSubject(visit: row.historyEntry),
                trailingSymbol: row.trailingSymbol,
                trailingStyle: AnyShapeStyle(.tertiary),
                accessibilityLabel: row.accessibilityLabel,
                accessibilityID: BrowserUtilityAccessibilityID.historyRow(row.id),
                activate: { actions.openHistoryEntry(row.historyEntry, assignment) })
        case .download:
            return nil
        }
    }

    private func pageRow(for page: Page) -> some View {
        Button(action: page.activate) {
            BrowserUtilityListRowLabel(
                title: page.title,
                subtitle: page.subtitle
            ) {
                TabFaviconView(
                    subject: page.favicon,
                    profileID: assignment.profileID
                )
                .browserLibraryBadge(item)
            } trailing: {
                Image(systemName: page.trailingSymbol)
                    .foregroundStyle(page.trailingStyle)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(page.accessibilityLabel)
        .accessibilityIdentifier(page.accessibilityID)
        .modifier(BrowserLibraryRowMenu(item: item))
    }

    private func archiveSubtitle(_ row: ArchiveUtilityRow) -> Text {
        let subtitle = Text(verbatim: row.subtitle)
        guard row.history == nil else { return subtitle }
        let mark = Text(Image(systemName: row.subtitleSymbol))
        let icon = CrestStatusTone(row.subtitleTone).map { mark.foregroundStyle($0.color) } ?? mark
        return Text("\(icon) \(subtitle)")
    }
}

extension BrowserUtilityListRow: @MainActor Equatable {
    static func == (lhs: BrowserUtilityListRow, rhs: BrowserUtilityListRow) -> Bool {
        lhs.item == rhs.item && lhs.assignment == rhs.assignment
    }
}

private struct BrowserUtilityDownloadRow: View {
    let item: BrowserUtilityListItem
    let row: DownloadRowPresentation
    let assignment: BrowserSpaceRuntimeAssignment
    let actions: BrowserUtilityListActions

    private var download: DownloadState { row.download }

    var body: some View {
        HStack(spacing: 0) {
            Group {
                if let primaryDestination = row.primaryDestination {
                    Button {
                        actions.openDownload(download.id, primaryDestination, assignment)
                    } label: {
                        label
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity)
                    .browserDownloadFilePickUp(row, style: .row) {
                        actions.openDownload(download.id, primaryDestination, assignment)
                    }
                } else {
                    label
                        .accessibilityElement(children: .ignore)
                }
            }
            .accessibilityLabel(Text(verbatim: row.accessibilityLabel))
            .accessibilityValue(Text(verbatim: row.accessibilitySummary))

            BrowserDownloadRowAction(row: row, assignment: assignment, actions: actions)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(
            BrowserUtilityAccessibilityID.downloadRow(download.id)
        )
    }

    private var label: some View {
        BrowserDownloadRowLabel(
            row: row,
            picture: BrowserDownloadThumbnail(row: row, style: .row).browserDownloadPickUpPicture()
                .browserLibraryBadge(item)
                // A little larger than a page's icon, the picture stands
                // centred in the same column, so every row's title lines up.
                .frame(width: BrowserUtilityListMetrics.iconSize, height: BrowserUtilityListMetrics.iconSize))
    }
}

/// A download's row as the Library lists it: the file's picture, its name,
/// and where its transfer stands.
struct BrowserDownloadRowLabel<Picture: View>: View {
    let row: DownloadRowPresentation
    let picture: Picture

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var availableWidth: CGFloat = 0

    var body: some View {
        HStack(alignment: .center, spacing: BrowserUtilityListMetrics.iconSpacing) {
            picture
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(row.download.filename)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                details
                    .font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, BrowserUtilityListMetrics.contentInset)
        .padding(.trailing, CrestSpacing.extraSmall)
        .padding(.vertical, CrestSpacing.small)
        .contentShape(.rect)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            availableWidth = width
        }
    }

    @ViewBuilder
    private var details: some View {
        let primary = line(row.primaryText, needsAttention: row.primaryNeedsAttention)
        if let secondaryText = row.secondaryText {
            let secondary = line(secondaryText, needsAttention: row.secondaryNeedsAttention)
            if row.allowsInlineLayout, !dynamicTypeSize.isAccessibilitySize,
                availableWidth >= DownloadRowPresentation.inlineMinimumWidth
            {
                HStack(spacing: 6) {
                    primary
                    Text("·").foregroundStyle(.tertiary)
                    secondary
                }
                .lineLimit(1)
            } else {
                VStack(alignment: .leading, spacing: CrestSpacing.extraExtraSmall) {
                    primary
                    secondary
                }
            }
        } else {
            primary
        }
    }

    /// One line of the details, shortened where the row is narrow. What went
    /// wrong is read whole, and so is every line at the accessibility sizes.
    private func line(_ text: String, needsAttention: Bool) -> some View {
        Text(verbatim: text)
            .foregroundStyle(needsAttention ? AnyShapeStyle(CrestColor.danger) : AnyShapeStyle(.secondary))
            .lineLimit(needsAttention || dynamicTypeSize.isAccessibilitySize ? nil : 1)
    }
}
