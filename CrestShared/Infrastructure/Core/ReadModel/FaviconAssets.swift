import Foundation
import Observation

/// The images tabs wear, by tab. The bytes are native assets the core never
/// sees: it records only which tab wears which image. The issuer of a command
/// offers the images it holds, and each session change places, keeps, copies
/// or drops them by the rules its record documents. Each tab's image is
/// observed on its own, so a new favicon redraws only its tab, and each is
/// stored before it is announced; see `BrowserStoreFirstObservable`.
@MainActor
@Observable
final class FaviconAssets {
    // MARK: - Types

    /// The images the issuer of a command holds: `assigned` for the tab the
    /// core tells to adopt the image its page reported, `placed`, by tab, for
    /// the tabs the command places that had none, and `imported`, by the
    /// position of each Space an import brings, the images of that Space's
    /// tabs, open or archived.
    struct Offer {
        var assigned: Data?
        var placed: [UUID: Data] = [:]
        var imported: [[UUID: Data]] = []
    }

    /// An image a tab wears, with the fingerprint of its bytes, taken once
    /// when the image is set so a view compares images without reading them.
    struct Image: Hashable {
        let data: Data
        let identity: BrowserFaviconPayloadIdentity

        init(_ data: Data) {
            self.data = data
            identity = BrowserFaviconPayloadIdentity(hashing: data)
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(identity)
        }

        static func == (lhs: Image, rhs: Image) -> Bool {
            lhs.identity == rhs.identity
        }
    }

    /// One tab's image, observed on its own.
    @MainActor
    @Observable
    fileprivate final class Slot: BrowserStoreFirstObservable {
        var image: Image? {
            get { observed(\.imageStorage, as: \.image) }
            set { publish(newValue, into: \.imageStorage, as: \.image) }
        }
        @ObservationIgnored private var imageStorage: Image?

        var data: Data? { image?.data }

        init(image: Image?) {
            imageStorage = image
        }
    }

    // MARK: - Variables

    @ObservationIgnored private var slots: [UUID: Slot] = [:]
    /// The image each saved or pinned tab keeps for the page at its saved
    /// address, which it wears again when it returns there. Read only then,
    /// so nothing observes it.
    @ObservationIgnored private var savedImages: [UUID: BrowserSavedFavicon] = [:]
    /// Tabs whose saved page's image changed since `keeper` last took it.
    @ObservationIgnored private var savedChanges: Set<UUID> = []
    /// The offer of the command whose changes are being applied, by workspace.
    @ObservationIgnored private var offers: [UUID: Offer] = [:]
    /// Tabs a change of the batch being applied removed, whose images stay
    /// for a later change that places them again.
    @ObservationIgnored private var detached: Set<UUID> = []
    /// Counts the tabs that gained an image without a slot of their own, so
    /// the readers of a tab the read model does not hold yet hear when it
    /// gains one. Every tab a change places gets a slot, even an empty one,
    /// so a tab the read model holds is observed through its slot alone and
    /// an image another tab gains never redraws it.
    private var additions: Int {
        get { observed(\.additionsStorage, as: \.additions) }
        set { publish(newValue, into: \.additionsStorage, as: \.additions) }
    }
    @ObservationIgnored private var additionsStorage = 0
    /// Hands over the image a page reported, which leaves the store that kept
    /// it until a tab adopted it.
    @ObservationIgnored var takePageImage: (UUID) -> Data? = { _ in nil }
    /// Where the images of the one workspace whose session the core keeps in
    /// its file are kept beside that file, or nil for a core that keeps
    /// nothing.
    @ObservationIgnored private var keeper: (workspaceID: UUID, store: any BrowserFaviconStoring)?
    /// The open tabs of the kept workspace whose images `keeper` last took,
    /// each with the fingerprint of the image it wore then, or none.
    @ObservationIgnored private var kept: [UUID: BrowserFaviconPayloadIdentity?] = [:]
    /// Tabs whose images were adopted from another tab's file on launch and
    /// therefore still need to be written under their own tab ID.
    @ObservationIgnored private var unkeptImages: Set<UUID> = []
    /// Whether any tab slot or membership changed since `keepImages` last ran.
    @ObservationIgnored private var needsKeepSync = false

    // MARK: - Actions - Reading

    /// The image the tab wears, or nil when it wears none.
    func image(of tabID: UUID) -> Data? {
        icon(of: tabID)?.data
    }

    /// The image the tab wears with its fingerprint, or nil when it wears
    /// none. Reading it observes only the tab's own slot.
    func icon(of tabID: UUID) -> Image? {
        guard let slot = slots[tabID] else {
            _ = additions
            return nil
        }
        return slot.image
    }

    // MARK: - Actions - Keeping

    /// Follow the workspace just loaded from `store`. Only tabs repaired
    /// under new identities need their images written back on this pass.
    func keep(_ workspace: WorkspaceModel, in store: any BrowserFaviconStoring) {
        keeper = (workspace.id, store)
        kept = [:]
        keepImages(of: workspace, opening: true)
    }

    /// Brings the kept images in line with `workspace`, when it is the kept
    /// one: an open tab whose image changed since the store last took it is
    /// written, one that wore an image and now wears none loses it from the
    /// store too, and the images of tabs it no longer holds open go, or on
    /// opening the images of every tab it no longer holds open.
    func keepImages(of workspace: WorkspaceModel, opening: Bool = false) {
        guard let keeper, keeper.workspaceID == workspace.id else { return }
        guard opening || needsKeepSync || !savedChanges.isEmpty else { return }
        var open: [UUID: BrowserFaviconPayloadIdentity?] = [:]
        for space in workspace.spaces.models {
            for tab in space.tabs.models {
                let icon = slots[tab.id]?.image
                open.updateValue(icon?.identity, forKey: tab.id)
                if opening && !unkeptImages.contains(tab.id) { continue }
                let previous = kept[tab.id]
                if let previous, previous == icon?.identity { continue }
                if icon == nil, let previous, previous != nil {
                    keeper.store.forgetFavicon(tabID: tab.id)
                } else {
                    keeper.store.reconcile(icon?.data, tabID: tab.id)
                }
            }
        }
        for tabID in savedChanges where open.index(forKey: tabID) != nil {
            keeper.store.keepSavedFavicon(savedImages[tabID], tabID: tabID)
        }
        savedChanges.removeAll()
        unkeptImages.removeAll()
        if opening || kept.keys.contains(where: { open.index(forKey: $0) == nil }) {
            keeper.store.pruneFavicons(keeping: Set(open.keys))
        }
        kept = open
        needsKeepSync = false
    }

    // MARK: - Actions - Offers

    /// Holds the images the issuer of a command in `workspaceID` offers until
    /// it withdraws them, once the core's changes for the command are applied.
    func offer(_ offer: Offer, in workspaceID: UUID) {
        offers[workspaceID] = offer
    }

    func withdrawOffer(in workspaceID: UUID) {
        offers[workspaceID] = nil
    }

    // MARK: - Actions - Changes

    /// Tabs a change placed where they were not before: each keeps the image
    /// it wore, even one a change earlier in the batch removed, and a tab that
    /// wore none takes the one the issuer offered, or an empty slot.
    func place(_ tabIDs: some Sequence<UUID>, in workspaceID: UUID) {
        let offer = offers[workspaceID]
        for tabID in tabIDs {
            detached.remove(tabID)
            needsKeepSync = true
            guard slots[tabID]?.data == nil else { continue }
            setImage(offer?.placed[tabID], of: tabID)
        }
    }

    /// Images the platform kept before its session reached the read model,
    /// such as the ones a launch reads from disk: each tab `holds` names that
    /// wears none takes its own.
    func adopt(_ images: [UUID: Data], holding holds: (UUID) -> Bool) {
        // Tabs of the same site often load identical files. Share their
        // immutable bytes within this batch, keeping a separate slot per tab.
        var loaded: Set<Image> = []
        for (tabID, data) in images where slots[tabID]?.data == nil && holds(tabID) {
            install(loaded.insert(Image(data)).memberAfterInsert, on: tabID)
        }
    }

    /// The saved pages' images the platform kept before its session reached
    /// the read model, as a launch reads them from disk: each tab `holds`
    /// names that keeps none takes its own. A tab in `unkept`, such as one a
    /// repair gave a new identity, has none of its own on disk yet, so the
    /// store takes it on the next keeping.
    func adoptSaved(
        _ images: [UUID: BrowserSavedFavicon], unkept: Set<UUID> = [], holding holds: (UUID) -> Bool
    ) {
        unkeptImages.formUnion(unkept)
        for (tabID, image) in images where savedImages[tabID] == nil && holds(tabID) {
            if let current = slots[tabID]?.data, current == image.data {
                savedImages[tabID] = BrowserSavedFavicon(address: image.address, data: current)
            } else {
                savedImages[tabID] = image
            }
            if unkept.contains(tabID) { savedChanges.insert(tabID) }
        }
    }

    /// The tab's saved page is the one whose favicon address is `address`,
    /// and the image it wears now is that page's; without an address or an
    /// image it keeps none.
    func keepSavedImage(of tabID: UUID, for address: String?) {
        let image = address.flatMap { address in
            slots[tabID]?.data.map { BrowserSavedFavicon(address: address, data: $0) }
        }
        guard savedImages[tabID] != image else { return }
        savedImages[tabID] = image
        savedChanges.insert(tabID)
    }

    /// The tab returned to its saved address: it wears the image kept for the
    /// page whose favicon address is `address`, or none, and never the image
    /// of the page it left.
    func wearSavedImage(of tabID: UUID, for address: String?) {
        setImage(savedImages[tabID].flatMap { $0.address == address ? $0.data : nil }, of: tabID)
    }

    /// Tabs a change removed keep their images until the batch ends.
    func detach(_ tabIDs: some Sequence<UUID>) {
        detached.formUnion(tabIDs)
    }

    /// A copy shows the image its source wears, or the one offered for it.
    func copy(_ sourceTabID: UUID, to copyTabID: UUID, in workspaceID: UUID) {
        setImage(slots[sourceTabID]?.data ?? offers[workspaceID]?.placed[sourceTabID], of: copyTabID)
    }

    /// Each tab an import placed wears the image its issuer offered for the
    /// tab it came from. Every image is read before any is set.
    func place(imported tabs: [ImportedTab], in workspaceID: UUID) {
        let offered = offers[workspaceID]?.imported ?? []
        let images = tabs.map { tab in
            (tab.tabID, offered.indices.contains(tab.source) ? offered[tab.source][tab.sourceTabID] : nil)
        }
        for (tabID, image) in images {
            detached.remove(tabID)
            setImage(image, of: tabID)
        }
    }

    /// A tab told to adopt an image wears the one `pageID` reported, which
    /// moves here from the page's store, or with no page the one its command's
    /// issuer offered, and keeps its own when neither holds one; one told not
    /// to adopt wears none.
    func assign(adopts: Bool, to tabID: UUID, in workspaceID: UUID, from pageID: UUID?) {
        guard adopts else {
            setImage(nil, of: tabID)
            return
        }
        let offered = if let pageID { takePageImage(pageID) } else { offers[workspaceID]?.assigned }
        if let offered { setImage(offered, of: tabID) }
    }

    /// The batch ended: a removed tab that `holds` says no workspace holds
    /// any longer loses its image.
    func finishBatch(holding holds: (UUID) -> Bool) {
        for tabID in detached where !holds(tabID) {
            slots.removeValue(forKey: tabID)?.image = nil
            savedImages[tabID] = nil
            needsKeepSync = true
        }
        detached.removeAll()
    }

    private func setImage(_ data: Data?, of tabID: UUID) {
        if let slot = slots[tabID], slot.data == data { return }
        install(data.map(Image.init), on: tabID)
    }

    private func install(_ image: Image?, on tabID: UUID) {
        if let slot = slots[tabID] {
            slot.image = image
            needsKeepSync = true
        } else {
            slots[tabID] = Slot(image: image)
            if image != nil {
                additions &+= 1
                needsKeepSync = true
            }
        }
    }
}

extension FaviconAssets: BrowserStoreFirstObservable {}
