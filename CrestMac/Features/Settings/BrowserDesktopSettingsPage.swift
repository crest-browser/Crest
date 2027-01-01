import SwiftUI

struct BrowserDesktopSettingsPage: View {
    // MARK: - Variables

    let browser: BrowserStore
    let destination: SettingsDestination
    let spaceAccess: BrowserSpaceAccessController
    @Environment(\.browserSettingsTabState) private var tab
    let select: (SettingsDestination) -> Void
    let peek: (() -> Void)?
    @Environment(\.browserSettingsUsesLiveSidebar) private var liveSidebar
    @State private var confirmation: BrowserSettingsConfirmation?
    @Environment(\.browserOpenWebsite) private var openWebsite
    @Environment(\.browserSettingsOpenSpace) private var openSpace
    @Environment(\.filterListUpdater) private var updater
    @State private var sheet: SettingsSurface?

    // MARK: - Actions - Presentation

    var body: some View {
        content
            .onChange(of: destination) {
                confirmation = nil
                sheet = nil
            }
            .browserSettingsConfirmation($confirmation)
            .browserSettingsSheet($sheet) { surface in
                nativeSection(surface)
            }
    }

    private var content: some View {
        let preview = !liveSidebar && (destination == .lookAndFeel || destination == .moreCustomization)
        let space = preview ? browser.shownSpace.map(BrowserSpaceAppearance.init(space:)) : nil
        let locked = destination == .links ? browser.lockedRouteDestinationSpaces : []
        return BrowserLookAndFeelPreviewLayout(space: space, showsPreview: preview) { inline in
            VStack(spacing: 0) {
                if inline {
                    BrowserLookAndFeelPreview(space: space, fillsHeight: true)
                        .frame(maxHeight: BrowserLookAndFeelPreviewMetrics.inlineCropHeight)
                        .padding(BrowserSettingsLayout.formMinimumInset)
                }
                // Discard the document containing route patterns as soon as a destination locks.
                page.id(locked.isEmpty)
                if !locked.isEmpty {
                    Form { BrowserLockedLinkRoutesSection(spaces: locked, spaceAccess: spaceAccess) }
                        .formStyle(.grouped)
                        .scrollContentBackground(.hidden)
                        .frame(maxWidth: BrowserSettingsLayout.formColumnWidth)
                }
            }
        }
    }

    @ViewBuilder
    private func nativeSection(_ surface: SettingsSurface) -> some View {
        switch surface {
        case .appIcon: BrowserPlatformAppIconSettingsSection()
        case .translationLanguages: BrowserTranslationLanguagesSettingsSection()
        case .dataPortability: BrowserDataPortabilitySection(browser: browser, spaceAccess: spaceAccess)
        case .softwareUpdates: BrowserSoftwareUpdateSettingsSection()
        case .systemPermissions: BrowserSystemPermissionSettingsSection(browser: browser, spaceAccess: spaceAccess)
        default: EmptyView()
        }
    }

    private var page: some View {
        BrowserInternalPage(
            page: BrowserSettingsPageSession(
                browser: browser, destination: destination, tab: tab, select: select, present: { sheet = $0 },
                openSpace: openSpace, openWebsite: openWebsite, updater: updater, peek: peek,
                confirm: { confirmation = $0 }),
            scroll: tab?.scroll(for: destination), preparation: tab?.preparation
        )
        .accessibilityIdentifier(destination.formAccessibilityIdentifier)
    }
}
