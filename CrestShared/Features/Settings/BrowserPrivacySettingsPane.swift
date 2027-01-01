import SwiftUI

/// What a Space keeps and what it has already been told about individual
/// sites. Ad blocking holds for every Space, so it has a pane of its own.
struct BrowserPrivacySettingsPane: View {
    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController
    let permissionCenter: BrowserSitePermissionCenter

    @State private var selectedSpaceID: UUID?
    @State private var confirmsReset = false
    @State private var browsingData: BrowserSpaceBrowsingData?

    var body: some View {
        BrowserSettingsPane(.privacy) {
            BrowserPrivacySpaceSection(selectedSpaceID: $selectedSpaceID, spaces: browser.spaceModels)

            if let selectedSpace, let browsingData, browsingData.assignment == selection {
                spacePage(selectedSpace, data: browsingData)
                    .id(browsingData.assignment)
            } else if let selectedSpace, spaceAccess.isLocked(selectedSpace) {
                BrowserSettingsPrivateSpaceAccessSection(
                    space: selectedSpace,
                    accessController: spaceAccess,
                    detail: "Unlock this Space to see its privacy settings."
                )
            }
        }
        .crestRepairsSpaceSelection($selectedSpaceID, in: browser)
        .onChange(of: selection, initial: true) {
            confirmsReset = false
            browsingData = selection.map { BrowserSpaceBrowsingData(browser: browser, assignment: $0) }
        }
        .confirmationDialog(
            "Reset All",
            isPresented: $confirmsReset,
            titleVisibility: .visible
        ) {
            Button("Reset All", role: .destructive, action: resetAll)
            Button("Cancel", role: .cancel) {}
        } message: {
            if let selectedSpace, selectedSpace.groupMembers.count > 1 {
                Text("Makes every site ask again in this Space and the others of its group")
            } else {
                Text("Makes every site ask again in this Space")
            }
        }
    }

    private func spacePage(_ space: SpaceModel, data: BrowserSpaceBrowsingData) -> some View {
        BrowserSettingsCorePage(
            destination: .privacy, core: browser.core,
            question: SettingsSpaceTabContent(
                tab: .privacy, workspaceID: browser.profileSettingsBrowser.family.workspaceID,
                spaceID: space.id, systemFeatures: []
            ),
            surfaces: BrowserSettingsSurfaceViews(
                spaceLockView: BrowserSpaceAccessPolicySection(
                    browser: browser, space: space, spaceAccess: spaceAccess),
                savedSitePermissionsView: BrowserSavedSitePermissionSection(
                    records: records, permissionCenter: permissionCenter, resetAll: { confirmsReset = true }
                ),
                websiteDataView: BrowserWebsiteDataSection(list: data),
                clearBrowsingDataView: BrowserClearBrowsingDataSection(data: data)
            ),
            wrapsForm: false
        )
    }

    private var records: [SitePermissionRecordState] {
        guard let selection else { return [] }
        return permissionCenter.records(in: selection.spaceID)
    }

    private var selectedSpace: SpaceModel? {
        guard let selectedSpaceID else { return nil }
        return browser.spaceModel(selectedSpaceID)
    }

    private var selection: BrowserSpaceRuntimeAssignment? {
        guard let selectedSpace, !spaceAccess.isLocked(selectedSpace), !browser.isDeleting(selectedSpace.id) else {
            return nil
        }
        return BrowserSpaceRuntimeAssignment(space: selectedSpace)
    }

    private func resetAll() {
        guard let selection else { return }
        permissionCenter.reset(spaceID: selection.spaceID)
    }
}
