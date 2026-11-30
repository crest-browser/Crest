import Foundation

/// The halves of a Space's editor on iPhone and iPad.
struct BrowserSpaceEditorSection: Hashable, Identifiable, Sendable {
    // MARK: - Types

    /// Each half shows its own pane, so the editor switches over the kind.
    enum Kinds: Sendable {
        case appearance
        case settings
    }

    // MARK: - Static Variables

    static let appearance = BrowserSpaceEditorSection(
        kind: .appearance, name: "appearance", title: "Appearance", sections: [.crestStudio])
    static let settings = BrowserSpaceEditorSection(
        kind: .settings, name: "settings", title: "Details",
        sections: [.spaceBrowsing, .spaceSeparatePinnedTabs, .spaceLock, .spaceDownloads, .spaceDeletion])

    /// Every half, in the picker's order.
    static let all: [BrowserSpaceEditorSection] = [appearance, settings]

    // MARK: - Variables

    let kind: Kinds
    let name: String
    let title: LocalizedStringResource

    /// The settings sections the half draws, so a search result for one of
    /// them opens this half.
    let sections: [BrowserSettingsSection]

    var id: String { name }

    // MARK: - Initializers

    private init(kind: Kinds, name: String, title: LocalizedStringResource, sections: [BrowserSettingsSection]) {
        self.kind = kind
        self.name = name
        self.title = title
        self.sections = sections
    }

    // MARK: - Actions - Lookup

    /// The half that draws `section`, or nil for a section drawn above both.
    static func drawing(_ section: BrowserSettingsSection) -> BrowserSpaceEditorSection? {
        all.first { $0.sections.contains(section) }
    }

    // MARK: - Actions - Identity

    static func == (lhs: BrowserSpaceEditorSection, rhs: BrowserSpaceEditorSection) -> Bool {
        lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}
