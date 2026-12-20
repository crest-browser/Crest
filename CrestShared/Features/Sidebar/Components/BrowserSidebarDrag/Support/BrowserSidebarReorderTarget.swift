import CoreGraphics
import Foundation

// MARK: - Types

/// A drop a target makes of a lift: the core's intent, the other Space it
/// moves the lift to, if any, which the window follows when the core moves it
/// there, and whether the lift leaves its Space.
struct BrowserSidebarDrop {
    let landing: SidebarLandingPlace
    var destination: SpaceModel? = nil
    /// The other Space whose list the lift lands in, which the window lays out
    /// beside the lift's own and never follows it to.
    var receivingSpace: SpaceModel? = nil
    /// Whether the lift leaves the Space it was lifted in, so a selection it
    /// carried is let go rather than kept selected where it landed.
    var leavesSpace = false
}

/// Where a lifted sidebar item will land when released.
struct BrowserSidebarReorderTarget: Equatable, Sendable {
    // MARK: - Types

    /// An insertion into an ordered section of `space`'s sidebar.
    struct Insertion: Equatable, Sendable {
        let section: BrowserSidebarReorderSection
        let beforeID: BrowserSidebarReorderItemID?
        let index: Int
        let space: BrowserSpaceRuntimeAssignment
    }

    /// An insertion into the split-view cards shown for a Space.
    struct SplitInsertion: Equatable, Sendable {
        let assignment: BrowserSpaceRuntimeAssignment
        let index: Int
    }

    /// Self-describing landing kind for a resolved drop target. Each kind
    /// carries its own verdict, drop-intent builder, preview shape and landing
    /// frame resolution rather than switching on a case tag.
    struct Kind: Equatable, Sendable {
        // MARK: - Types

        private enum Identity: Equatable, Sendable {
            case insert(Insertion)
            case intoFolder(UUID, BrowserSpaceRuntimeAssignment)
            case tabRow(BrowserSidebarReorderItemID, part: Int)
            case space(BrowserSpaceRuntimeAssignment)
            case splitInsert(SplitInsertion)
        }

        typealias LandingFrameResolver =
            @MainActor @Sendable (
                BrowserSidebarReorderLayout,
                () -> (layout: BrowserPinnedTabReorderLayout, frame: CGRect, emptyHeight: CGFloat)?,
                [BrowserSidebarReorderItemID: BrowserSidebarReorderGeometry.RegisteredRow]
            ) -> CGRect?

        // MARK: - Variables

        private let identity: Identity
        let insertion: Insertion?
        let splitInsertion: SplitInsertion?
        let landingZone: BrowserSidebarReorderZone.Target?
        /// The row in the list the lift lands on, such as a tab it makes a
        /// folder with, or nil for a landing between rows or outside the list.
        let landingRowID: BrowserSidebarReorderItemID?

        var targetedFolderID: UUID? {
            if case .intoFolder(let folderID, _) = identity { folderID } else { nil }
        }

        /// The parts across the row the lift lands on, lit where it is, or
        /// nil for a landing that lands on no tab's row.
        let tabDrop: BrowserSidebarTabDrop.Highlight?

        /// Whether a lift let go here glides into a surface that stands
        /// already, a folder, a Space or the part of a tab's row, and fades
        /// there, rather than settling into a row that opens for it.
        var landsOnSurface: Bool {
            landingZone != nil || tabDrop != nil
        }
        private let resolveVerdict:
            @MainActor @Sendable (BrowserSidebarLiftPlan, DropTargetList) -> BrowserSidebarDropVerdict
        private let resolveDrop:
            @MainActor @Sendable (BrowserSidebarLiftPlan, SpaceModel, BrowserStore) -> BrowserSidebarDrop?
        private let resolvePreviewShape: @Sendable (BrowserTabDragPreviewShape?) -> BrowserTabDragPreviewShape?
        private let resolveLandingFrame: LandingFrameResolver

        // MARK: - Actions - Factories

        /// Insert into an ordered section of `space`'s sidebar before
        /// `beforeID` (`nil` appends). `index` is the resolved slot, used to
        /// displace neighbours. A section of another Space than the lift's
        /// moves the lift there, and the window stays where it is.
        static func insert(
            section: BrowserSidebarReorderSection,
            beforeID: BrowserSidebarReorderItemID?,
            index: Int,
            space: BrowserSpaceRuntimeAssignment
        ) -> Self {
            let insertion = Insertion(section: section, beforeID: beforeID, index: index, space: space)
            return Self(
                identity: .insert(insertion),
                insertion: insertion,
                splitInsertion: nil,
                landingZone: nil,
                landingRowID: nil,
                tabDrop: nil,
                resolveVerdict: { plan, targets in
                    plan.verdict(onList: section.list(in: targets, spaceID: space.spaceID))
                },
                resolveDrop: { _, lifted, browser in
                    guard let receiving = receivingSpace(space, liftedIn: lifted, of: browser) else { return nil }
                    let (placement, folderID) = section.list(in: receiving)
                    let crosses = receiving.id != lifted.id
                    return BrowserSidebarDrop(
                        landing: .sidebarListGap(
                            SidebarListGap(
                                section: placement, folderID: folderID, beforeRowID: beforeID?.rowID,
                                spaceID: crosses ? receiving.id : nil)),
                        receivingSpace: crosses ? receiving : nil, leavesSpace: crosses
                    )
                },
                resolvePreviewShape: { _ in section.restingPreviewShape },
                resolveLandingFrame: { layout, pinned, _ in
                    if section.usesGridOrdering, let pinned = pinned() {
                        return pinned.layout.frame(for: .gap, in: pinned.frame)
                    }
                    return layout.gapFrame
                }
            )
        }

        /// Land inside a collapsed folder of `space`'s sidebar.
        static func intoFolder(_ folderID: UUID, space: BrowserSpaceRuntimeAssignment) -> Self {
            Self(
                identity: .intoFolder(folderID, space),
                insertion: nil,
                splitInsertion: nil,
                landingZone: .folder(folderID),
                landingRowID: .folder(folderID),
                tabDrop: nil,
                resolveVerdict: { plan, targets in
                    plan.verdict(onList: targets.lists.first { $0.spaceID == space.spaceID && $0.folderID == folderID })
                },
                resolveDrop: { _, lifted, browser in
                    guard let receiving = receivingSpace(space, liftedIn: lifted, of: browser),
                        let folder = receiving.folders.model(folderID)
                    else { return nil }
                    let crosses = receiving.id != lifted.id
                    return BrowserSidebarDrop(
                        landing: .sidebarListGap(
                            SidebarListGap(
                                section: folder.location, folderID: folderID, beforeRowID: nil,
                                spaceID: crosses ? receiving.id : nil)),
                        receivingSpace: crosses ? receiving : nil, leavesSpace: crosses
                    )
                },
                resolvePreviewShape: { _ in .row },
                resolveLandingFrame: { layout, _, rows in
                    rows[.folder(folderID)].flatMap { layout.frame(for: $0.row) }
                }
            )
        }

        /// Make a split or a folder with an open tab, as the lit part of its
        /// row says.
        static func tabRow(_ highlight: BrowserSidebarTabDrop.Highlight) -> Self {
            let part = highlight.litPart
            let rowID = highlight.rowID
            return Self(
                identity: .tabRow(rowID, part: highlight.lit),
                insertion: nil,
                splitInsertion: nil,
                landingZone: nil,
                landingRowID: rowID,
                tabDrop: highlight,
                resolveVerdict: { _, targets in
                    part.isOffered(by: targets) ? .allowed : .unavailable
                },
                resolveDrop: { _, _, _ in
                    BrowserSidebarDrop(landing: part.landing)
                },
                resolvePreviewShape: { _ in .favicon },
                resolveLandingFrame: { layout, _, rows in
                    rows[rowID].flatMap { layout.frame(for: $0.row) }.map { frame in
                        let width = frame.width / CGFloat(max(highlight.parts.count, 1))
                        return CGRect(
                            x: frame.minX + width * CGFloat(highlight.lit), y: frame.minY, width: width,
                            height: frame.height)
                    }
                }
            )
        }

        /// Move to another space.
        static func space(_ assignment: BrowserSpaceRuntimeAssignment) -> Self {
            Self(
                identity: .space(assignment),
                insertion: nil,
                splitInsertion: nil,
                landingZone: .space(assignment),
                landingRowID: nil,
                tabDrop: nil,
                resolveVerdict: { plan, targets in
                    guard targets.spaceIDs.contains(assignment.spaceID) else { return .unavailable }
                    return plan.verdict(onSpace: assignment.spaceID)
                },
                resolveDrop: { _, _, browser in
                    guard let destinationSpace = browser.spaceModel(assignment.spaceID),
                        destinationSpace.profileID == assignment.profileID
                    else { return nil }
                    return BrowserSidebarDrop(
                        landing: .sidebarSpaceTile(SidebarSpaceTile(spaceID: assignment.spaceID)),
                        destination: destinationSpace,
                        leavesSpace: true
                    )
                },
                resolvePreviewShape: { resting in resting },
                resolveLandingFrame: { _, _, _ in nil }
            )
        }

        /// Join the cards the content area is presenting, as the card at
        /// `index` among them. The index counts presented cards only — the drop
        /// placeholder is not one of them — so it stays put as the row of cards
        /// shifts to make room.
        static func splitInsert(assignment: BrowserSpaceRuntimeAssignment, index: Int) -> Self {
            let split = SplitInsertion(assignment: assignment, index: index)
            return Self(
                identity: .splitInsert(split),
                insertion: nil,
                splitInsertion: split,
                landingZone: nil,
                landingRowID: nil,
                tabDrop: nil,
                resolveVerdict: { _, targets in
                    BrowserSidebarDropVerdict(targets.split.map { $0.refusal })
                },
                resolveDrop: { plan, space, _ in
                    // The cards on show are the shown tab's split, so the shown tab is
                    // the one the lift joins, and a window showing one tab makes a split.
                    guard assignment.spaceID == space.id, let shown = plan.targets?.split?.tabID else {
                        return nil
                    }
                    return BrowserSidebarDrop(
                        landing: .sidebarSplitSlot(SidebarSplitSlot(targetTabID: shown, index: index))
                    )
                },
                resolvePreviewShape: { _ in .webpageCard },
                resolveLandingFrame: { _, _, _ in nil }
            )
        }

        /// The Space `assignment` names, the lift's own or another the
        /// window lays out beside it, while it keeps that profile.
        @MainActor
        private static func receivingSpace(
            _ assignment: BrowserSpaceRuntimeAssignment, liftedIn lifted: SpaceModel, of browser: BrowserStore
        ) -> SpaceModel? {
            if assignment.spaceID == lifted.id { return lifted }
            guard let space = browser.spaceModel(matching: assignment), browser.presentsSpace(space.id) else {
                return nil
            }
            return space
        }

        // MARK: - Actions - Verdicts

        /// What the core says of dropping `plan`'s lift here, from the drop
        /// `targets` it listed as the lift began: whether it may land, the
        /// rule that refuses it, or that the core offers no such target.
        @MainActor
        func verdict(in plan: BrowserSidebarLiftPlan, targets: DropTargetList) -> BrowserSidebarDropVerdict {
            resolveVerdict(plan, targets)
        }

        // MARK: - Actions - Dropping

        /// The drop that lands `selection`, lifted in `space` of `browser`'s
        /// window, here: the core's intent, the Space the window follows the
        /// lift to, if any, and whether it leaves its Space; nil where the
        /// target no longer stands.
        @MainActor
        func drop(
            lifting plan: BrowserSidebarLiftPlan, in space: SpaceModel, from browser: BrowserStore
        ) -> BrowserSidebarDrop? {
            resolveDrop(plan, space, browser)
        }

        // MARK: - Actions - Presentation

        /// The shape a lifted tab takes over this target, or `resting`, the
        /// shape it keeps where the target says nothing of its own.
        func previewShape(resting: BrowserTabDragPreviewShape?) -> BrowserTabDragPreviewShape? {
            resolvePreviewShape(resting)
        }

        /// Where a lift released here settles in the sidebar, from the lift's
        /// `layout`, the `pinned` grid's and the registered `rows`; nil where it
        /// leaves the sidebar.
        @MainActor
        func landingFrame(
            layout: BrowserSidebarReorderLayout,
            pinned: @autoclosure () -> (layout: BrowserPinnedTabReorderLayout, frame: CGRect, emptyHeight: CGFloat)?,
            rows: [BrowserSidebarReorderItemID: BrowserSidebarReorderGeometry.RegisteredRow]
        ) -> CGRect? {
            resolveLandingFrame(layout, pinned, rows)
        }

        // MARK: - Actions - Equality

        static func == (lhs: Self, rhs: Self) -> Bool {
            lhs.identity == rhs.identity
        }
    }

    // MARK: - Variables

    let kind: Kind
}
