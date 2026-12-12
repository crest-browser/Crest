import SwiftUI

/// One area of iPhone's and iPad's chrome that Left-handed layout moves to the
/// side a left thumb reaches, each kept on or off by a choice of its own.
///
/// An area swaps while Left-handed layout and its own choice are on and the
/// language reads left to right. A language read right to left already puts
/// these buttons on the left, so there the area stays as the language lays it
/// out. An area swaps by laying its parts out in the other order, never by
/// turning the layout direction around, so its text and gestures keep reading
/// as the language does.
struct BrowserLeftHandedArea: Sendable {
    // MARK: - Static Variables

    /// The page's bar and the Start Page's: Tabs on the left, Back and
    /// Forward on the right.
    static let pageBar = BrowserLeftHandedArea { $0.leftHandedPageBar }
    /// The address bar's buttons: Reload and Save Password on the left,
    /// Translate and the page's menu on the right.
    static let addressBarButtons = BrowserLeftHandedArea { $0.leftHandedAddressBarButtons }
    /// The tab list's bar: the Space's buttons on the left, New Tab and the
    /// sidebar toggle on the right.
    static let tabListButtons = BrowserLeftHandedArea { $0.leftHandedTabListButtons }
    /// Site Controls' header: the Space picker on the left, the page's site
    /// on the right.
    static let spacePicker = BrowserLeftHandedArea { $0.leftHandedSpacePicker }

    // MARK: - Variables

    /// Whether the person keeps this area's own choice on.
    private let isChosen: @MainActor @Sendable (BrowserDeviceAppearanceStore) -> Bool

    // MARK: - Initializers

    private init(isChosen: @escaping @MainActor @Sendable (BrowserDeviceAppearanceStore) -> Bool) {
        self.isChosen = isChosen
    }

    // MARK: - Actions - Layout

    /// Whether the area lays its parts out the other way round, in a layout
    /// that runs `layoutDirection`, as `appearance` chooses.
    @MainActor
    func isSwapped(
        in layoutDirection: LayoutDirection, appearance: BrowserDeviceAppearanceStore = .shared
    ) -> Bool {
        layoutDirection == .leftToRight && appearance.leftHandedLayout && isChosen(appearance)
    }
}
