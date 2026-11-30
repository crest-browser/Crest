import Foundation

/// How a touch shell lays out the Spaces page: one scrolling page, or the
/// live sidebar's workspace with a toolbar over its Appearance and Details
/// halves. Each draws Space sections the other doesn't, so a search lists
/// only the sections the page will draw.
struct MobileSpaceSettingsLayout: Sendable {
    // MARK: - Static Variables

    /// One page with the Space list, its group and a way into Crest Studio,
    /// which opens over the page rather than on it.
    static let page = MobileSpaceSettingsLayout(omits: [.crestStudio])

    /// The workspace, whose toolbar picks the Space and whose Appearance half
    /// is Crest Studio itself, so it draws no list, group or way in.
    static let workspace = MobileSpaceSettingsLayout(omits: [.spaceList, .spaceGroup, .spaceCustomization])

    // MARK: - Variables

    /// Private, so the memberwise initializer is too: only the layouts above
    /// exist.
    private let omits: [BrowserSettingsSection]

    // MARK: - Actions - Lookup

    /// The layout the Spaces page takes, the workspace where Settings shows
    /// beside the live sidebar.
    static func shown(usesLiveSidebar: Bool) -> MobileSpaceSettingsLayout {
        usesLiveSidebar ? workspace : page
    }

    /// Whether the layout draws `target`'s section.
    func draws(_ target: BrowserSettingsTarget) -> Bool {
        !omits.contains(target.section)
    }
}
