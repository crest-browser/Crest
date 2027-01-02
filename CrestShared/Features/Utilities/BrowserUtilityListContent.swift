import Foundation
import SwiftUI

// MARK: - Types

/// Whether a Library list has waited long enough for another view's rows
/// that the shell covers it while they are answered.
struct BrowserUtilityListLoadingKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

extension EnvironmentValues {
    /// Whether the shell covers a Library list while its rows are answered,
    /// so the list shows no progress of its own beneath the cover.
    @Entry var browserUtilityListLoadingIsCovered = false
}

/// Keeps the previous rows in place while the window's new Library view loads.
struct BrowserUtilityListContent: View {
    // MARK: - Variables

    let surface: BrowserUtilitySurface
    let space: SpaceModel
    /// The browser whose core answers for the list.
    let browser: BrowserStore
    let actions: BrowserUtilityListActions
    var dismissOnBlankSpace: (() -> Void)? = nil
    /// The images the listed tabs wear, as the read model holds them.
    var favicons: FaviconAssets? = nil
    /// Whether the list draws rows or tiles.
    var layout: LibraryLayout = .list

    @Environment(\.browserSpaceContentIsLocked) private var isLocked
    @Environment(\.sidebarSpaceIsSelected) private var isSpaceSelected
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @State private var nearEnd = false
    @State private var loaded: BrowserUtilityLoadedList?
    /// The list whose wait has run long enough to cover, or nil.
    @State private var coveredListing: BrowserUtilityListing?
    /// The view the list shows, which follows `surface` as its page slides
    /// in, or nil until the list first appears.
    @State private var shownSurface: BrowserUtilitySurface?
    /// Which way the pages slide, which the page leaving reads as it goes.
    @State private var pageSlide = BrowserLibraryPageSlide()

    /// The view the list shows.
    private var shown: BrowserUtilitySurface {
        shownSurface ?? surface
    }

    private var isVisibleSpace: Bool {
        isSpaceSelected ?? true
    }

    var body: some View {
        // Capture the displayed visit and data revisions together.
        let draft = browser.library.draft(for: shown, in: isVisibleSpace && !isLocked ? space : nil)
        let currentRequest = request(for: draft)
        let viewID = draft?.visit.viewID
        let displayed = loadedList(for: currentRequest)
        let awaitedListing = awaitedListing(shown: displayed?.request, for: currentRequest)
        let isCovered = awaitedListing != nil && awaitedListing == coveredListing
        let current = displayed?.request == currentRequest ? draft : nil
        let next = current != nil && (nearEnd || voiceOver || switchControl) ? displayed?.answer.next : nil
        let shown = shown
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                BrowserLibraryFilters(
                    browser: browser, draft: current, surface: shown,
                    chips: currentRequest.chips,
                    selection: current == nil ? nil : displayed?.answer.review,
                    apply: { browser.library.edit($0, replacing: $1, in: viewID) },
                    remove: browser.library.clear
                )
                .id(viewID)
                BrowserUtilityListPresentation(
                    presentationRequest: isCovered ? nil : displayed?.request,
                    answer: displayed?.answer,
                    state: browser.core.state,
                    actions: actions,
                    dismissOnBlankSpace: dismissOnBlankSpace,
                    layout: layout
                )
                .allowsHitTesting(current != nil)
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    geometry.contentSize.height > 0 && geometry.visibleRect.maxY + 500 >= geometry.contentSize.height
                } action: { _, close in
                    nearEnd = close
                }
                .environment(
                    \.libraryRowActions,
                    current.map {
                        BrowserLibraryRowActions(browser: browser, assignment: currentRequest.assignment, draft: $0)
                    }
                )
            }
            .id(shown)
            .transition(pageTransition)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .clipped()
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            pageSlide.width = width
        }
        .onAppear { shownSurface = shownSurface ?? surface }
        .onChange(of: surface) { old, new in
            slide(from: old, to: new)
        }
        .environment(\.browserFavicons, favicons)
        .accessibilityIdentifier(BrowserUtilityAccessibilityID.list(shown))
        .preference(key: BrowserUtilityListLoadingKey.self, value: isCovered)
        .task(id: next) {
            guard let next else { return }
            let page = await BrowserUtilityListAnswer.load(next, from: browser.core)
            guard !Task.isCancelled, var list = loaded, list.request == currentRequest, list.answer.next == next else {
                return
            }
            list.answer.append(page)
            show(list)
        }
        .task(
            id: LoadTrigger(request: currentRequest, isVisibleSpace: isVisibleSpace),
            priority: isVisibleSpace ? .userInitiated : .utility
        ) {
            await browser.libraryLists.load(
                currentRequest, in: space, isVisibleSpace: isVisibleSpace,
                replacing: loaded?.request, show: show)
        }
        .task(id: awaitedListing) {
            await cover(awaitedListing)
        }
    }

    private struct LoadTrigger: Equatable {
        let request: BrowserUtilityListRequest
        let isVisibleSpace: Bool
    }

    private func request(for draft: LibraryDraft?) -> BrowserUtilityListRequest {
        BrowserUtilityListRequest(
            surface: shown,
            space: space,
            state: browser.core.state,
            draft: draft, isUnlocked: !isLocked
        )
    }

    /// The rows last loaded, or nil when they are another Space's or the list
    /// has yet to load.
    private func loadedList(for current: BrowserUtilityListRequest) -> BrowserUtilityLoadedList? {
        if loaded?.request == current { return loaded }
        if isVisibleSpace, let preview = current.preview, let kept = browser.libraryLists.list(for: preview) {
            return kept
        }
        guard let loaded, loaded.request.hasSamePresentationOwnership(as: current) else { return nil }
        return loaded
    }

    /// The list `request` waits for when no rows of its own view are shown,
    /// or nil when they are, if only for an earlier search.
    private func awaitedListing(
        shown: BrowserUtilityListRequest?, for request: BrowserUtilityListRequest
    ) -> BrowserUtilityListing? {
        if let shown, shown.showsSameView(as: request) { return nil }
        return request.listing
    }

    // MARK: - Actions - Sliding

    /// A view after the one leaving comes in from the trailing side and the
    /// one leaving goes out the leading side, as Spaces do; Reduce Motion
    /// fades one into the other. The page leaving reads its way as it goes,
    /// so it goes the way the page coming in comes.
    private var pageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let resting = BrowserLibraryPageOffset(slide: pageSlide, side: \.restingSide)
        let arriving = BrowserLibraryPageOffset(slide: pageSlide, side: \.arrivingSide)
        let leaving = BrowserLibraryPageOffset(slide: pageSlide, side: \.leavingSide)
        return .asymmetric(
            insertion: .modifier(active: arriving, identity: resting),
            removal: .modifier(active: leaving, identity: resting))
    }

    /// Slides `new` in on the Space pager's timeline, which the picker's
    /// selection moves on in the same turn.
    private func slide(from old: BrowserUtilitySurface, to new: BrowserUtilitySurface) {
        pageSlide.forward = new.libraryViewRank >= old.libraryViewRank
        withAnimation(reduceMotion ? CrestMotion.reducedMotionFade : SpacePagerSettlement.standardAnimation) {
            shownSurface = new
        }
    }

    // MARK: - Actions - Loading

    private func show(_ list: BrowserUtilityLoadedList) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { loaded = list }
    }

    /// Covers the list once its wait for `listing` runs long enough to
    /// notice, so a view that is answered at once never flashes the cover.
    @MainActor
    private func cover(_ listing: BrowserUtilityListing?) async {
        if coveredListing != nil { coveredListing = nil }
        guard let listing else { return }
        try? await Task.sleep(for: CrestMotion.loadingCueDelay)
        guard !Task.isCancelled else { return }
        coveredListing = listing
    }
}

/// Which way the Library's pages slide, and how far: a page's width. The
/// page leaving reads it as it goes, after the view coming in has set it.
@MainActor
private final class BrowserLibraryPageSlide {
    // MARK: - Variables

    /// Whether the page coming in stands after the one leaving.
    var forward = true
    /// How wide a page is, which is how far it slides.
    var width: CGFloat = 0

    /// Where a page coming in starts: the trailing side for a later view.
    var arrivingSide: CGFloat { forward ? 1 : -1 }
    /// Where a page leaving ends: the leading side as a later view comes in.
    var leavingSide: CGFloat { -arrivingSide }
    var restingSide: CGFloat { 0 }
}

/// A page of the Library a page's width to one side of its place, along the
/// layout's direction.
private struct BrowserLibraryPageOffset: ViewModifier {
    let slide: BrowserLibraryPageSlide
    let side: KeyPath<BrowserLibraryPageSlide, CGFloat>

    func body(content: Content) -> some View {
        content.offset(x: slide.width * slide[keyPath: side])
    }
}

#Preview("History Results", traits: .fixedLayout(width: 360, height: 420)) {
    let browser = BrowserUtilityListPreviewFixture.historyBrowser
    if let space = browser.spaceModel(BrowserUtilityListPreviewFixture.historySpace.id) {
        BrowserUtilityListContent(
            surface: .history,
            space: space,
            browser: browser,
            actions: BrowserUtilityListActions()
        )
    }
}
