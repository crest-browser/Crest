import SwiftUI

/// Setup and data portability — the pane a reader opens to move Crest, not to use it.
///
/// The shells provide the setup actions they can offer. The shared pane owns their
/// presentation and the common data-portability surface.
struct BrowserAdvancedSettingsPane: View {
    let browser: BrowserStore
    let spaceAccess: BrowserSpaceAccessController
    let setupActions: [BrowserAdvancedSetupAction]
    var showsMacOSImportRequirement = false
    /// Opens Feature Flags, where a shell keeps it under this pane.
    var openFeatureFlags: (() -> Void)? = nil

    var body: some View {
        BrowserSettingsCoreDestination(
            destination: .advanced, browser: browser,
            nativeSections: [
                .dataPortability: {
                    AnyView(
                        BrowserDataPortabilitySection(
                            browser: browser, spaceAccess: spaceAccess,
                            showsMacOSImportRequirement: showsMacOSImportRequirement
                        )
                    )
                }
            ],
            openDestination: { _ in openFeatureFlags?() },
            actionLabel: actionLabel
        )
    }

    private func actionLabel(_ item: SettingsItem, title: String) -> AnyView? {
        let names: [SettingsItem: String] = [
            .rerunOnboarding: "rerun-onboarding",
            .reviewAndCustomizeSetup: "manual-setup",
            .importFromAnotherBrowser: "import-browser",
        ]
        guard let name = names[item], let action = setupActions.first(where: { $0.id == name }) else { return nil }
        return AnyView(
            BrowserAdvancedSetupActionButton(
                setupAction: BrowserAdvancedSetupAction(
                    id: action.id, title: LocalizedStringKey(title), symbol: action.symbol, help: action.help,
                    identifier: action.identifier, action: action.action
                )
            )
        )
    }
}
