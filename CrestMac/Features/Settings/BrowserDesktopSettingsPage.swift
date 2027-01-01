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
    @State private var confirmation: SettingsConfirmedCommit?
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
            .sheet(isPresented: Binding(get: { sheet != nil }, set: { if !$0 { sheet = nil } })) {
                VStack {
                    Form { nativeSection }
                        .formStyle(.grouped)
                    Button("Done") { sheet = nil }
                        .keyboardShortcut(.defaultAction)
                        .padding(.bottom, CrestSpacing.large)
                }
                .frame(
                    width: sheet == .appIcon
                        ? BrowserSettingsLayout.minimumPageWidth : BrowserSettingsLayout.formColumnWidth, height: 500)
            }
            .confirmationDialog(
                confirmation?.title ?? "",
                isPresented: Binding(get: { confirmation != nil }, set: { if !$0 { confirmation = nil } }),
                presenting: confirmation
            ) { question in
                Button(question.confirmTitle, role: question.isDestructive ? .destructive : nil) {
                    if (try? browser.core.send(question.intent)) != nil, question.intent is ResetDeviceAppearance {
                        BrowserMacDockTile.shared.resetIcon()
                        BrowserMacDockTile.shared.keep(.system)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: { question in
                Text(question.message)
            }
    }

    @ViewBuilder
    private var content: some View {
        if !liveSidebar && (destination == .lookAndFeel || destination == .moreCustomization) {
            let space = browser.shownSpace.map(BrowserSpaceAppearance.init(space:))
            BrowserLookAndFeelPreviewLayout(space: space) { inline in
                VStack(spacing: 0) {
                    if inline {
                        BrowserLookAndFeelPreview(space: space, fillsHeight: true)
                            .frame(maxHeight: BrowserLookAndFeelPreviewMetrics.inlineCropHeight)
                            .padding(BrowserSettingsLayout.formMinimumInset)
                    }
                    page
                }
            }
        } else {
            let locked = destination == .links ? browser.lockedRouteDestinationSpaces : []
            VStack(spacing: 0) {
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
    private var nativeSection: some View {
        switch sheet {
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
