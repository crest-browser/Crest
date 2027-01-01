import SwiftUI

struct BrowserDesktopSettingsPage: View {
    // MARK: - Variables

    let browser: BrowserStore
    let destination: SettingsDestination
    let assets: BrowserInternalPage.Assets
    let scroll: BrowserNativeScrollState
    let select: (SettingsDestination) -> Void
    let peek: (() -> Void)?
    @Binding var failed: Bool
    @State private var confirmation: SettingsConfirmedCommit?
    @State private var showsIcon = false

    // MARK: - Actions - Presentation

    var body: some View {
        BrowserInternalPage(
            assets: assets,
            page: BrowserSettingsPageSession(
                browser: browser, destination: destination, icon: { showsIcon = true },
                more: { select(.moreCustomization) }, peek: peek, confirm: { confirmation = $0 }),
            scroll: scroll, failed: $failed
        )
        .accessibilityIdentifier(destination.formAccessibilityIdentifier)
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
}
