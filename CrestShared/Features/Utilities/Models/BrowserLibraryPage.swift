import Foundation

/// A place the Library opens rather than lists in the sidebar: the Space
/// manager, which lays every Space out over the window, or Settings, in a tab
/// of its own. Each page carries what its tile shows and how it opens. Pages
/// are equal when their names are.
struct BrowserLibraryPage: Hashable, Identifiable, Sendable {
    // MARK: - Variables

    /// Every Space as a card over the window, to arrange the Spaces and move
    /// what they hold between them. Its tile closes them again.
    static let spaces = BrowserLibraryPage(name: "spaces", title: "Spaces", systemImage: "rectangle.split.3x1") {
        browser in
        browser.presentSpaceManager(!browser.showsSpaceManager)
        return false
    }
    /// Settings, for Crest and for each Space, in its tab.
    static let settings = BrowserLibraryPage(name: "settings", title: "Settings", systemImage: "gearshape") {
        browser in
        browser.openSettings() != nil
    }

    /// The pages the Library offers, in the order it shows them.
    static let all = [spaces, settings]

    let name: String
    let title: LocalizedStringResource
    let systemImage: String
    /// Opens the page in a window, answering whether the window now shows a
    /// tab of it.
    private let opening: @MainActor @Sendable (BrowserStore) -> Bool

    var id: String { name }

    // MARK: - Initializers

    private init(
        name: String, title: LocalizedStringResource, systemImage: String,
        opening: @escaping @MainActor @Sendable (BrowserStore) -> Bool
    ) {
        self.name = name
        self.title = title
        self.systemImage = systemImage
        self.opening = opening
    }

    // MARK: - Actions - Opening

    /// Opens the page in the window `browser` stands for, answering whether
    /// the window now shows a tab of it, which the page area then selects.
    @MainActor
    func open(in browser: BrowserStore) -> Bool {
        opening(browser)
    }

    // MARK: - Actions - Equality

    static func == (lhs: BrowserLibraryPage, rhs: BrowserLibraryPage) -> Bool {
        lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}
