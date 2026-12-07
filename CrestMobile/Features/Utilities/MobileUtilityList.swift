import SwiftUI

/// A Space's history, archive or downloads in a sheet on iPhone and iPad: the
/// shared list for `surface`, or no Space when the Space is gone or locked.
struct MobileUtilityList: View {
    // MARK: - Variables

    let surface: BrowserUtilitySurface
    let space: SpaceModel?
    /// The browser whose core answers for the list.
    let browser: BrowserStore
    var downloads: [DownloadState] = []
    var searchText = ""
    let actions: BrowserUtilityListActions
    var favicons: FaviconAssets?
    /// Whether the list draws rows or tiles.
    var layout: LibraryLayout = .list

    var body: some View {
        if let space {
            BrowserUtilityListContent(
                surface: surface, space: space, browser: browser, downloads: downloads, searchText: searchText,
                filter: .everything, actions: actions, favicons: favicons, layout: layout
            )
            .modifier(MobileUtilityListLoadingCover())
        } else {
            ContentUnavailableView {
                Label {
                    Text("No Space").font(CrestTypography.displayPage)
                } icon: {
                    Image(systemName: "square.grid.2x2")
                }
            }
        }
    }
}
