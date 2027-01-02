import SwiftUI

/// One of the Library's tiles: a page closed into the archive, a visit, or a
/// download, each opening as its row does. A finished file shows itself and
/// drags out to wherever it is dropped.
struct BrowserUtilityGridTile: View {
    // MARK: - Variables

    let item: BrowserUtilityListItem
    let assignment: BrowserSpaceRuntimeAssignment
    let actions: BrowserUtilityListActions

    @Environment(\.libraryRowActions) private var library
    @Environment(\.libraryDownloadSource) private var downloads
    @Environment(\.browserFavicons) private var favicons

    var body: some View {
        switch item {
        case .archive(let row):
            page(
                title: row.archivedTab.tab.shownTitle, subtitle: row.tileSubtitle,
                favicon: BrowserTabFaviconSubject(tab: row.archivedTab.tab, image: favicons?.icon(of: row.id)),
                label: row.accessibilityLabel, id: BrowserTabAccessibilityID.archivedRow(row.id))
        case .history(let row):
            page(
                title: row.title, subtitle: row.tileSubtitle, favicon: BrowserTabFaviconSubject(visit: row),
                label: row.accessibilityLabel, id: BrowserUtilityAccessibilityID.historyRow(row.id))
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

    private func page(
        title: String, subtitle: String, favicon: BrowserTabFaviconSubject, label: String, id: String
    ) -> some View {
        Button {
            library?.open(item, then: actions.didOpenPage)
        } label: {
            BrowserUtilityGridTileLabel(title: title, subtitle: Text(verbatim: subtitle)) {
                TabFaviconView(subject: favicon, profileID: assignment.profileID, size: DesignGlyph.libraryTile.size)
                    .browserLibraryBadge(item, size: BrowserLibraryBadge.tileSize)
            } badge: {
                TabFaviconView(subject: favicon, profileID: assignment.profileID)
            }
        }
        .buttonStyle(Self.tileStyle)
        .accessibilityLabel(Text(verbatim: label))
        .accessibilityIdentifier(id)
        .modifier(BrowserLibraryRowMenu(item: item))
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
