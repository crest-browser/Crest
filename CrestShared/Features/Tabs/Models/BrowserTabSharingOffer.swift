import Foundation

/// The switch a Space's running share offers now, as the core answers it: the
/// capture, the revision the offer was built from, and the page each tab it may
/// capture instead stands for. Empty when the Space offers no switch, which is
/// the only answer a shell whose pages cannot be shared sees.
struct BrowserTabSharingOffer: Equatable, Sendable {
    // MARK: - Static Variables

    /// A Space that offers no switch now: none of its captures may switch, or
    /// one already waits for its engine's report.
    static let none = Self(capturingPageID: nil, sessionID: nil, revision: 0, destinationPages: [:])

    // MARK: - Variables

    /// The page running the capture a switch would move.
    let capturingPageID: UUID?

    /// The capture as the engine last reported it.
    let sessionID: UUID?

    /// The revision of the capture the offer was built from. A request sends
    /// it back, so the core refuses one made from a view it no longer honors.
    let revision: Int64

    /// The page a tab holds, for each tab the capture may share instead.
    let destinationPages: [UUID: UUID]

    // MARK: - Initializers

    /// The offer as the core's answer names it, resolving pages to the tabs the
    /// core hosts them in. A destination whose page has no tab, as a Quick
    /// Window's, is never offered.
    @MainActor
    init(_ options: SharedTabSwitchOptions, pages: [UUID: PageStateModel]) {
        var destinationPages: [UUID: UUID] = [:]
        for pageID in options.destinations {
            guard let tabID = pages[pageID]?.tabID else { continue }
            destinationPages[tabID] = pageID
        }
        self.init(
            capturingPageID: options.capturingPageID,
            sessionID: options.sessionID,
            revision: options.revision,
            destinationPages: destinationPages
        )
    }

    private init(capturingPageID: UUID?, sessionID: UUID?, revision: Int64, destinationPages: [UUID: UUID]) {
        self.capturingPageID = capturingPageID
        self.sessionID = sessionID
        self.revision = revision
        self.destinationPages = destinationPages
    }

    // MARK: - Actions - Reading

    /// Whether the Space offers a switch at all.
    var offersSwitch: Bool { sessionID != nil && !destinationPages.isEmpty }

    /// The page the tab holds, when the capture may share that tab instead.
    func page(for tabID: UUID) -> UUID? { destinationPages[tabID] }
}
