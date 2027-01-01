import SwiftUI

struct BrowserSettingsDestinationPage: View {
    let destination: BrowserSettingsDestination
    var tabAssignment: BrowserTabRuntimeAssignment? = nil
    let browser: BrowserStore
    let pages: BrowserPagePool
    let cloudSync: BrowserCloudSyncController
    let spaceAccess: BrowserSpaceAccessController
    let dataDeleter: any BrowserSpaceDataDeleting
    let shortcuts: BrowserShortcutStore
    let spaceSettingsPresentation: BrowserSpaceSettingsPresentationState
    /// Shows another destination, for a page that leads to one.
    let select: (BrowserSettingsDestination) -> Void

    @State private var passwordSearchText = ""

    var body: some View {
        BrowserSettingsPage(destination: destination, back: back) {
            if destination.usesDesktopFormOnMac {
                VStack(spacing: 0) {
                    if destination == .adBlocking, browser.core.state.filterLists.level.blocksContent,
                        let error = pages.contentBlockingErrorDescription
                    {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(CrestColor.warning)
                    }
                    BrowserDesktopSettingsPage(
                        browser: browser, destination: destination, spaceAccess: spaceAccess,
                        select: select, peek: testPeek)
                }
            } else {
                nativePage
            }
        }
    }

    private var nativePage: some View {
        BrowserSettingsDestinationRouter(
            destination: destination,
            browser: browser,
            spaceAccess: spaceAccess,
            dataDeleter: dataDeleter,
            cloudSync: cloudSync,
            permissionCenter: pages.permissionCenter,
            contentBlockingErrorDescription:
                pages.contentBlockingErrorDescription,
            passwordLayout: .macOSPage,
            passwordSearchText: $passwordSearchText,
            importFromAnotherBrowser: { _ = try? browser.core.send(OpenSetup(entry: .importBrowser)) },
            shortcuts: shortcuts,
            requestedSpaceID: requestedSpaceID,
            requestRevision: acceptsExternalRoute ? spaceSettingsPresentation.revision : 0,
            featureFlagsSpace: featureFlagsSpace
        )
    }

    /// The page a sub-page returns to.
    private var back: BrowserSettingsPageBack? {
        destination.parent.map { parent in
            BrowserSettingsPageBack(title: parent.title) { select(parent) }
        }
    }

    /// Opens a sample Peek over this Settings tab, so a person can try the
    /// size they chose.
    private var testPeek: (() -> Void)? {
        guard destination == .links, let tabAssignment else { return nil }
        return { pages.presentPeek(.sample(over: tabAssignment)) }
    }

    private var acceptsExternalRoute: Bool {
        guard let tabAssignment else { return true }
        return spaceSettingsPresentation.requestedAssignment
            == BrowserSpaceRuntimeAssignment(
                spaceID: tabAssignment.spaceID, profileID: tabAssignment.profileID)
    }

    private var requestedSpaceID: UUID? {
        acceptsExternalRoute ? spaceSettingsPresentation.requestedSpaceID(in: browser) : nil
    }

    private var featureFlagsSpace: SpaceModel? {
        let space: SpaceModel?
        if let tabAssignment {
            space = browser.spaceModel(
                matching: BrowserSpaceRuntimeAssignment(
                    spaceID: tabAssignment.spaceID, profileID: tabAssignment.profileID))
        } else {
            space = browser.shownSpace
        }
        guard let space,
            !spaceAccess.isLocked(space)
        else { return nil }
        return space
    }
}
