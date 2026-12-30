import Foundation

struct BrowserQuickWindowRequest: Equatable, Identifiable, Sendable {
    private static let emptyLookupURL: URL = {
        var components = URLComponents()
        components.scheme = "crest"
        components.host = "quick-window"
        return components.url ?? URL(fileURLWithPath: "/")
    }()

    let id: UUID
    let url: URL
    let spaceAssignment: BrowserSpaceRuntimeAssignment
    let targetWindowID: UUID?
    let sourcePresentation: BrowserPeekSourcePresentation?
    /// The page the core already opened for the window, a popup window a
    /// page asked for, which its target window hosts until the Quick Window
    /// takes it. A window a relaunch restores has none and loads `url`.
    let openedPageID: UUID?
    /// The schemeless input validated for the initial palette navigation.
    let paletteFallbackInput: String?

    var spaceID: UUID { spaceAssignment.spaceID }

    var assignment: BrowserSpaceRuntimeAssignment {
        spaceAssignment
    }

    init(
        id: UUID = UUID(),
        url: URL,
        spaceAssignment: BrowserSpaceRuntimeAssignment,
        targetWindowID: UUID? = nil,
        sourcePresentation: BrowserPeekSourcePresentation? = nil,
        openedPageID: UUID? = nil,
        paletteFallbackInput: String? = nil
    ) {
        self.id = id
        self.url = url
        self.spaceAssignment = spaceAssignment
        self.targetWindowID = targetWindowID
        self.sourcePresentation = sourcePresentation
        self.openedPageID = openedPageID
        self.paletteFallbackInput = paletteFallbackInput
    }

    static func empty(
        id: UUID = UUID(),
        spaceAssignment: BrowserSpaceRuntimeAssignment,
        targetWindowID: UUID? = nil
    ) -> BrowserQuickWindowRequest {
        BrowserQuickWindowRequest(
            id: id,
            url: emptyLookupURL,
            spaceAssignment: spaceAssignment,
            targetWindowID: targetWindowID
        )
    }

    var initialURL: URL? {
        url == Self.emptyLookupURL ? nil : url
    }
}
