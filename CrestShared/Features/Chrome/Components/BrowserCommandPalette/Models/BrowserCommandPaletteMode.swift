import Foundation

/// What opened the palette: a new tab, a new tab beside the shown one in
/// Split View, or editing the address of the tab a window shows, which starts
/// the query at that address.
enum BrowserCommandPaletteMode: Equatable, Hashable, Sendable {
    case newTab
    case newSplit
    case editLocation(String)

    // MARK: - Variables

    var surface: PaletteSurface {
        switch self {
        case .newTab: .newTab
        case .newSplit: .newSplit
        case .editLocation: .location
        }
    }

    var initialQuery: String {
        switch self {
        case .newTab, .newSplit: ""
        case .editLocation(let address): address
        }
    }

    /// The query a palette opened this way over a page at `address` starts
    /// with, whatever address the mode carries.
    func initialQuery(over address: String) -> String {
        switch self {
        case .newTab, .newSplit: ""
        case .editLocation: address
        }
    }
}
