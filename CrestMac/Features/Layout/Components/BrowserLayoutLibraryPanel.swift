import SwiftUI

/// The Library as a sidebar of its own, for a layout with no wide side
/// holding the Space's pieces for it to cover: a floating card that slides
/// in over the page from the window's edge nearest the button that opened
/// it, with its own search, on the Space swipe's spring, and away again as
/// it closes. The page keeps its size.
struct BrowserLayoutLibraryPanel: View {
    // MARK: - Static Variables

    /// The card's width: a standard sidebar's, with the room round its card.
    static let width = CGFloat(LayoutEdge.standardSideWidth)

    // MARK: - Variables

    let model: BrowserRootModel
    let edge: HorizontalEdge
    let commandSurfaceNamespace: Namespace.ID

    /// The list last shown, which the card keeps while it slides away.
    @State private var lastSurface: BrowserUtilitySurface?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var surface: BrowserUtilitySurface? {
        model.chrome.utilityPresentation.surface
    }

    // MARK: - Actions - Presentation

    var body: some View {
        let isOpen = surface != nil
        BrowserRootSidebarSurfaceLayer(
            presentation: isOpen ? .floating : .collapsed,
            width: Self.width,
            edge: edge,
            space: model.browser.shownSpace,
            reduceTransparency: reduceTransparency,
            spaces: model.browser.availableSpaces,
            hoverChanged: { _ in }
        ) {
            BrowserRootSidebarContextReader(model: model) { context in
                pages(context: context)
            }
            .modifier(SpacePagerColorScheme(spaces: model.browser.availableSpaces, shown: model.browser.shownSpace))
        }
        .frame(maxWidth: .infinity, alignment: edge == .leading ? .leading : .trailing)
        .animation(CrestMotion.spaceSwipe.unlessReducingMotion(reduceMotion), value: isOpen)
    }

    /// Each Space a swipe has in view, its own Library in the card, sliding
    /// across as the swipe goes, the way the Space's pages do, so an open
    /// Library stays open and pages with its Space.
    private func pages(context: BrowserSidebarContext) -> some View {
        let swipe = model.layoutSwipe
        let sample = swipe.sample
        let shownID = model.browser.shownSpace?.id
        return GeometryReader { proxy in
            ZStack(alignment: .top) {
                ForEach(swipe.spaceIDs(shownID: shownID), id: \.self) { spaceID in
                    if let space = model.browser.spaceModel(spaceID) {
                        list(in: space, context: context)
                            // Each page wears its own Space's ink, so the one
                            // a swipe leaves keeps it as it goes.
                            .modifier(SpaceColorScheme(branding: space.settings.look))
                            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                            .modifier(BrowserLayoutSpacePage(sample: sample, spaceID: spaceID, step: proxy.size.width))
                            .allowsHitTesting(spaceID == shownID)
                            .accessibilityHidden(spaceID != shownID)
                    }
                }
            }
            // A settling slide moves the pages on its own curve.
            .animation(swipe.settleAnimation, value: sample)
        }
        .clipped()
    }

    /// `space`'s Library on the list that opened it, with its search above
    /// its views, or the lock while the Space is locked.
    @ViewBuilder private func list(in space: SpaceModel, context: BrowserSidebarContext) -> some View {
        let isLocked = context.spaceAccess.isLocked(space)
        let utility = context.utilityPresentation
        if isLocked {
            BrowserLayoutBrowsingStandIn(kind: .openTabs, form: .column, isLocked: true)
        } else if let listed = surface ?? lastSurface {
            SpaceSidebarUtilityContent(
                surface: listed,
                space: space,
                browser: context.browser,
                favicons: context.browser.core.state.favicons,
                searchText: context.utilitySearchText,
                commandSurfaceNamespace: commandSurfaceNamespace,
                downloads: context.pageAccess.downloadCenter.items(for: space.profileID),
                actions: context.utilityActions,
                dismissOnBlankSpace: context.dismissUtilityOnBlankSpace,
                chooseSurface: utility.present,
                openPage: { page in
                    guard page.open(in: context.browser) else { return }
                    model.pages.select()
                },
                showsSearch: true,
                searchFocusRequest: utility.searchFocusRequest,
                consumeSearchFocusRequest: { request, surface in
                    guard !context.spaceAccess.isLocked(space) else { return false }
                    return utility.consumeSearchFocusRequest(request, for: surface)
                }
            )
            .padding(.top, CrestSpacing.small)
            .environment(\.sidebarSpacePresentation, SidebarSpacePresentation(space: space, isUnlocked: true))
            .onChange(of: self.surface, initial: true) { _, shown in
                if let shown { lastSurface = shown }
            }
        }
    }
}
