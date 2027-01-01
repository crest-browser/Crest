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
    @State private var showsIcon = false

    // MARK: - Actions - Presentation

    var body: some View {
        content
            .onChange(of: destination) {
                confirmation = nil
                showsIcon = false
            }
            .sheet(isPresented: $showsIcon) {
                VStack {
                    Form { BrowserPlatformAppIconSettingsSection() }
                        .formStyle(.grouped)
                    Button("Done") { showsIcon = false }
                        .keyboardShortcut(.defaultAction)
                        .padding(.bottom, CrestSpacing.large)
                }
                .frame(width: BrowserSettingsLayout.minimumPageWidth, height: 500)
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

    private var page: some View {
        BrowserInternalPage(
            page: BrowserSettingsPageSession(
                browser: browser, destination: destination, icon: { showsIcon = true },
                more: { select(.moreCustomization) }, peek: peek, confirm: { confirmation = $0 }),
            scroll: tab?.scroll(for: destination), preparation: tab?.preparation
        )
        .accessibilityIdentifier(destination.formAccessibilityIdentifier)
    }
}
