import Foundation

/// The session setup would leave, with each tab's image for its live preview.
@MainActor
struct BrowserSessionPreview {
    // MARK: - Variables

    private let session: SessionState
    /// The image each tab wears, by tab.
    let images: [UUID: Data]

    // MARK: - Initializers

    /// The session an import would leave: each tab it keeps wears the image
    /// `images` holds for it, or for the tab it was copied from, and each tab
    /// it brings wears none until the import takes it.
    init(importing preview: ImportedWorkspace, images: FaviconAssets) {
        let copies = Dictionary(preview.copied.map { ($0.copyTabID, $0.sourceTabID) }) { first, _ in first }
        let imported = Set(preview.imported.map(\.tabID))
        var kept: [UUID: Data] = [:]
        for space in preview.session.spaces {
            for tab in space.tabs where !imported.contains(tab.id) {
                kept[tab.id] = images.image(of: copies[tab.id] ?? tab.id)
            }
        }
        session = preview.session
        self.images = kept
    }

    // MARK: - Actions - Setup

    /// The session as a new window of Crest would open over it, with each
    /// Space the manual setup `draft` holds wearing the name, icon and look
    /// the setup gave it.
    func seed(wearing draft: SetupDraft?) -> SessionState.Seed {
        var seed = session.seed
        for entry in draft?.spaces ?? [] {
            guard let index = seed.spaces.firstIndex(where: { $0.id == entry.spaceID }) else { continue }
            let customization = entry.customization
            seed.spaces[index] = seed.spaces[index].wearing(
                customization.branding, symbol: customization.symbol, name: customization.name)
        }
        return seed
    }
}
