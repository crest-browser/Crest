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
    @State private var confirmation: BrowserSpaceSettingsSession.Confirmation?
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
        .confirmationDialog(
            confirmation?.change.title ?? "",
            isPresented: Binding(get: { confirmation != nil }, set: { if !$0 { confirmation = nil } }),
            presenting: confirmation
        ) { request in
            Button(request.change.confirmTitle, role: request.change.isDestructive ? .destructive : nil) {
                request.accept()
            }
            Button("Cancel", role: .cancel) {}
        } message: { request in
            Text(request.change.message)
        }
        .sheet(item: $sheet) { presented in
            VStack {
                Form {
                    if let current = browser.spaceModel(matching: presented.data.assignment), !access.isLocked(current)
                    {
                        switch presented.id {
                        case .websiteData: BrowserWebsiteDataSection(list: presented.data)
                        case .clearBrowsingData: BrowserClearBrowsingDataSection(data: presented.data)
                        default: EmptyView()
                        }
                    }
                }
                .formStyle(.grouped)
                Button("Done") { sheet = nil }
                    .keyboardShortcut(.defaultAction)
                    .padding(.bottom, CrestSpacing.large)
            }
            .frame(width: BrowserSettingsLayout.formColumnWidth, height: 500)
        }
    }
}
