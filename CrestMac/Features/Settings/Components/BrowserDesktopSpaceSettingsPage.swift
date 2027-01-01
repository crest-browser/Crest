import SwiftUI

/// The settings document and its native confirmations share a lifetime with one Space and profile.
struct BrowserDesktopSpaceSettingsPage: View {
    // MARK: - Types

    private struct DataSheet: Identifiable {
        let id: SettingsSurface
        let data: BrowserSpaceBrowsingData
    }

    // MARK: - Variables

    let browser: BrowserStore
    let space: SpaceModel
    let access: BrowserSpaceAccessController
    let permissions: BrowserSitePermissionCenter
    let tab: BrowserSettingsTabState
    @State private var confirmation: BrowserSettingsConfirmation?
    @State private var sheet: DataSheet?

    // MARK: - Actions - Presentation

    var body: some View {
        BrowserInternalPage(
            page: BrowserSpaceSettingsSession(
                browser: browser, space: space, tab: tab.spaceTab, access: access, permissions: permissions,
                select: { tab.navigation.selection = .destination($0) },
                present: { surface in
                    let assignment = BrowserSpaceRuntimeAssignment(space: space)
                    sheet = DataSheet(
                        id: surface, data: BrowserSpaceBrowsingData(browser: browser, assignment: assignment))
                }, confirm: { confirmation = $0 }),
            scroll: tab.scroll(forKey: "space-\(space.id)-\(tab.spaceTab.name)"), preparation: tab.preparation
        )
        .accessibilityIdentifier("settings-form-\(SettingsDestination.spaces.name)")
        .onChange(of: tab.spaceTab) {
            confirmation = nil
            sheet = nil
        }
        .browserSettingsConfirmation($confirmation)
        .browserSettingsSheet($sheet) { presented in
            if let current = browser.spaceModel(matching: presented.data.assignment), !access.isLocked(current) {
                switch presented.id {
                case .websiteData: BrowserWebsiteDataSection(list: presented.data)
                case .clearBrowsingData: BrowserClearBrowsingDataSection(data: presented.data)
                default: EmptyView()
                }
            }
        }
    }
}
