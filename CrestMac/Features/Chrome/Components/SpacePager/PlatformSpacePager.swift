import AppKit
import SwiftUI

extension EnvironmentValues {
    @Entry var spacePagerContentTopInsets: [UUID: CGFloat] = [:]
    /// The address band over the sidebar's pager, or nil where none comes
    /// and goes over it.
    @Entry var spacePagerAddressBand: SpacePagerAddressBand? = nil
    /// Whether the pager only leads the Spaces' motion where no side shows
    /// one: it draws nothing, takes no presses, and a swipe moves it only
    /// over the window's blank chrome.
    @Entry var spacePagerLeadsOnly = false
}

/// The address band over the sidebar's pager, which comes and goes as the
/// address bar changes place. As its height changes the pager draws its pages
/// where they stood and glides them to where they now lie along `spring`, or
/// moves them at once without one.
struct SpacePagerAddressBand {
    let height: CGFloat
    let spring: Spring?
}

/// SwiftUI supplies semantic state and content. AppKit owns only sidebar motion.
struct PlatformSpacePager<Content: View>: NSViewRepresentable {
    /// What every page draws beyond its own Space: as its key changes, every
    /// page takes a new root. Read as the pager updates, so a new key
    /// updates the pager.
    let pages: BrowserSpacePagerPages?
    let spaces: [SpaceModel]
    let selectedSpaceID: UUID
    let isInteractionLocked: Bool
    let spaceStep: BrowserSpaceStep?
    let selectSpace: (UUID) -> UUID
    @ViewBuilder let content: (SpaceModel, Bool) -> Content

    private var pageEnvironment = SpacePageEnvironment()

    func makeNSView(context: Context) -> SpacePagerViewport<Content> {
        SpacePagerViewport(frame: .zero)
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize, nsView: SpacePagerViewport<Content>, context: Context
    ) -> CGSize? {
        // The shell determines the viewport; retained pages fill that size.
        // Avoid native fitting traversing those page subtrees whenever their
        // scroll geometry changes.
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func updateNSView(_ view: SpacePagerViewport<Content>, context: Context) {
        let environment = context.environment
        let objects = pageEnvironment.objects
        view.follow(environment.spacePagerAddressBand)
        view.follow(environment.browserSidebarArrangement)
        view.leadsOnly = environment.spacePagerLeadsOnly
        view.update(
            spaces: spaces, selectedSpaceID: selectedSpaceID,
            isInteractionLocked: isInteractionLocked,
            spaceStep: spaceStep,
            reduceMotion: environment.accessibilityReduceMotion,
            layoutDirection: environment.layoutDirection,
            presentation: environment.spacePagerPresentation,
            contentTopInsets: environment.spacePagerContentTopInsets,
            bands: environment.spaceSidebarBands,
            pagesKey: pages?.key,
            selectSpace: selectSpace
        ) { space, isSelected in
            SpacePageRoot(
                content: content(space, isSelected),
                assignment: BrowserSpaceRuntimeAssignment(space: space), objects: objects)
        }
    }

    static func dismantleNSView(_ view: SpacePagerViewport<Content>, coordinator: ()) {
        view.teardown()
    }
}
