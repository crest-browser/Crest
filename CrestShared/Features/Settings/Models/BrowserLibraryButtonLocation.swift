import Foundation

/// Where the sidebar shows the Library button: in the corner beside the Space
/// switcher at the bottom, or in the top bar just after the sidebar toggle.
/// Stored by name, on this device only.
struct BrowserLibraryButtonLocation: Hashable, Sendable, Identifiable {
    // MARK: - Static Variables

    /// The corner of the Space switcher at the window's edge, where the
    /// button's list grows up out of it.
    static let bottom = BrowserLibraryButtonLocation(name: "bottom", title: "Bottom", opensDownward: false)

    /// The top bar beside the sidebar toggle, where the button's list hangs
    /// down from it, and the Space switcher runs the sidebar's full width.
    static let topBar = BrowserLibraryButtonLocation(name: "top-bar", title: "Top", opensDownward: true)

    static let all = [bottom, topBar]
    static let standard = bottom

    // MARK: - Variables

    /// The persisted spelling.
    let name: String
    let title: LocalizedStringResource
    /// Whether the list of downloads opens down from the button rather than
    /// up from it.
    let opensDownward: Bool

    var id: String { name }

    // MARK: - Initializers

    private init(name: String, title: LocalizedStringResource, opensDownward: Bool) {
        self.name = name
        self.title = title
        self.opensDownward = opensDownward
    }

    // MARK: - Actions - Persistence

    /// The location stored as `name`, or nil for a spelling this build does
    /// not know.
    static func named(_ name: String?) -> BrowserLibraryButtonLocation? {
        all.first { $0.name == name }
    }

    // MARK: - Actions - Identity

    static func == (lhs: BrowserLibraryButtonLocation, rhs: BrowserLibraryButtonLocation) -> Bool {
        lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}
