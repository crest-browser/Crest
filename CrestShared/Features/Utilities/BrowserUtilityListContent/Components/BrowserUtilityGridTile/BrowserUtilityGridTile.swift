import SwiftUI

/// One of the Library's tiles: a page closed into the archive, a visit, or a
/// download, each opening as its row does. A finished file shows itself and
/// drags out to wherever it is dropped.
struct BrowserUtilityGridTile: View {
    // MARK: - Static Variables

    private static let pageIconSize: CGFloat = 32

    // MARK: - Variables

    let item: BrowserUtilityListItem
    let assignment: BrowserSpaceRuntimeAssignment
    let actions: BrowserUtilityListActions

    @Environment(\.libraryDownloadSource) private var downloads
    @Environment(\.browserFavicons) private var favicons

    var body: some View {
        switch item {
        case .archive(let row):
            let archived = row.archivedTab
            Button {
                actions.restoreArchivedTab(archived.tab.id, assignment)
            } label: {
                BrowserUtilityGridTileLabel(
                    title: archived.tab.shownTitle,
                    subtitle: Text(verbatim: row.tileSubtitle)
                ) {
                    favicon(of: archived.tab, size: Self.pageIconSize)
                        .browserLibraryBadge(item, size: BrowserLibraryBadge.tileSize)
                } badge: {
                    favicon(of: archived.tab, size: TabFaviconMetrics.defaultSize)
                }
            }
            .buttonStyle(Self.tileStyle)
            .accessibilityLabel(Text(verbatim: row.accessibilityLabel))
            .accessibilityIdentifier(BrowserTabAccessibilityID.archivedRow(archived.tab.id))
            .modifier(BrowserLibraryRowMenu(item: item))

        case .history(let row):
            let entry = row.historyEntry
            Button {
                actions.openHistoryEntry(entry, assignment)
            } label: {
                BrowserUtilityGridTileLabel(
                    title: row.title,
                    subtitle: Text(verbatim: row.tileSubtitle)
                ) {
                    TabFaviconView(
                        subject: BrowserTabFaviconSubject(visit: entry), profileID: assignment.profileID,
                        size: Self.pageIconSize
                    )
                    .browserLibraryBadge(item, size: BrowserLibraryBadge.tileSize)
                } badge: {
                    TabFaviconView(subject: BrowserTabFaviconSubject(visit: entry), profileID: assignment.profileID)
                }
            }
            .buttonStyle(Self.tileStyle)
            .accessibilityLabel(Text(verbatim: row.accessibilityLabel))
            .accessibilityIdentifier(BrowserUtilityAccessibilityID.historyRow(entry.id))
            .modifier(BrowserLibraryRowMenu(item: item))

        case .download(let entry):
            if let row = downloads?.downloadRow(entry.id) {
                BrowserUtilityDownloadTile(item: item, row: row, assignment: assignment, actions: actions)
                    .modifier(BrowserLibraryRowMenu(item: item))
            }
        }
    }

    /// Tiles lie flat on the sidebar and take its hover and pressed surfaces,
    /// in the corners its layers take from the person's corner setting.
    static var tileStyle: CrestChromeButtonStyle {
        CrestChromeButtonStyle(controlSize: nil, cornerRadius: BrowserSidebarMetrics.layerCornerRadius())
    }

    // MARK: - Actions - Drawing

    private func favicon(of tab: TabState, size: CGFloat) -> some View {
        TabFaviconView(
            subject: BrowserTabFaviconSubject(tab: tab, image: favicons?.icon(of: tab.id)),
            profileID: assignment.profileID,
            size: size
        )
    }
}

/// A download's tile: the file as it looks once finished, its progress while
/// it arrives, and the control that pauses, resumes or retries it.
private struct BrowserUtilityDownloadTile: View {
    let item: BrowserUtilityListItem
    let row: DownloadRowPresentation
    let assignment: BrowserSpaceRuntimeAssignment
    let actions: BrowserUtilityListActions

    private var download: DownloadState { row.download }

    var body: some View {
        Group {
            if let primaryDestination = row.primaryDestination {
                Button {
                    actions.openDownload(download.id, primaryDestination, assignment)
                } label: {
                    label
                }
                .buttonStyle(BrowserUtilityGridTile.tileStyle)
                .browserDownloadFilePickUp(row, style: .tile) {
                    actions.openDownload(download.id, primaryDestination, assignment)
                }
                .accessibilityLabel(Text(verbatim: row.accessibilityLabel))
                .accessibilityValue(Text(verbatim: download.filename))
            } else {
                label
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: row.accessibilityLabel))
            }
        }
        .overlay(alignment: .topTrailing) {
            if !download.phase.isComplete {
                BrowserDownloadRowAction(row: row, assignment: assignment, actions: actions)
                    .padding(CrestSpacing.extraSmall)
            }
        }
        .accessibilityIdentifier(BrowserUtilityAccessibilityID.downloadRow(download.id))
    }

    private var label: some View {
        BrowserUtilityGridTileLabel(title: download.filename, subtitle: Text(verbatim: row.tileSubtitle)) {
            BrowserDownloadThumbnail(row: row, style: .tile)
                .browserLibraryBadge(item, size: BrowserLibraryBadge.tileSize, staysInside: true)
                .browserDownloadPickUpPicture()
        } badge: {
            EmptyView()
        }
    }
}
