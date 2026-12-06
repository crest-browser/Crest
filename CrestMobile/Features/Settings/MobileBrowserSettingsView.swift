import SwiftUI

struct MobileBrowserSettingsView: View {
    let browser: BrowserStore
    let pages: MobileBrowserPageStore
    let spaceAccess: BrowserSpaceAccessController
    let dataDeleter: any BrowserSpaceDataDeleting

    let isInTab: Bool
    @Bindable var state: MobileBrowserSettingsState
    var liveSpaceSelection: BrowserSettingsLiveSpaceSelection?
    @State private var search: BrowserSettingsSearch

    init(
        browser: BrowserStore,
        pages: MobileBrowserPageStore,
        spaceAccess: BrowserSpaceAccessController = BrowserSpaceAccessController(),
        dataDeleter: (any BrowserSpaceDataDeleting)? = nil,
        state: MobileBrowserSettingsState = MobileBrowserSettingsState(),
        isInTab: Bool = false,
        liveSpaceSelection: BrowserSettingsLiveSpaceSelection? = nil
    ) {
        self.state = state
        self.isInTab = isInTab
        self.liveSpaceSelection = liveSpaceSelection
        self.browser = browser
        self.pages = pages
        self.spaceAccess = spaceAccess
        self.dataDeleter = dataDeleter ?? pages
        _search = State(initialValue: BrowserSettingsSearch(core: browser.core))
    }

    var body: some View {
        MobileBrowserSettingsContent(
            browser: browser,
            pages: pages,
            spaceAccess: spaceAccess,
            dataDeleter: dataDeleter,
            selection: $state.selection,
            searchText: $state.searchText,
            path: $state.path,
            search: search,
            openSection: state.open
        )
        .environment(\.browserTabPreviewHosting, .hoverAndHold)
        .environment(\.browserSettingsSectionRequest, state.sectionRequest)
        .environment(\.browserSettingsOpeningTarget, state.sectionRequest.target)
        .task(id: searchQuestion) { search.ask(searchQuestion) }
        .onAppear {
            if isInTab { state.prepareForEmbeddedPresentation() }
        }
        .environment(\.browserSettingsIsTab, isInTab)
        .environment(\.browserSettingsSelectLiveSpace, liveSpaceSelection)
    }

    /// The sections search lists: every page's. A Space's sections are found
    /// by the Spaces and Privacy pages that hold them.
    private var searchQuestion: SettingsSearchIndex {
        SettingsSearchIndex(
            workspaceID: browser.family.workspaceID,
            systemFeatures: BrowserSettingsSearch.systemFeatures(browser: browser),
            spaceID: nil
        )
    }
}

#Preview("Mobile Settings") {
    let fixture = MobileBrowserPreviewFixture()
    MobileBrowserSettingsView(
        browser: fixture.browser,
        pages: fixture.pages,
        spaceAccess: fixture.spaceAccess
    )
    .environment(fixture.cloudSync)
    .environment(fixture.onboardingCoordinator)
    .environment(fixture.passkeyAccess)
}
