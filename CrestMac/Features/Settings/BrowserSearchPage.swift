import SwiftUI

/// Search uses the shared desktop form where it can display the user's language.
struct BrowserSearchPage: View {
    // MARK: - Variables

    let browser: BrowserStore
    @Environment(\.browserSettingsTabState) private var tab
    @State private var failed = false
    @State private var confirmation: SettingsConfirmedCommit?

    // MARK: - Actions - Presentation

    var body: some View {
        if !failed, let state = tab, let assets = BrowserInternalPage.assets {
            BrowserInternalPage(
                assets: assets, page: BrowserSearchPageSession(browser: browser) { confirmation = $0 },
                scroll: state.scroll(for: .search), failed: $failed
            )
            .accessibilityIdentifier(SettingsDestination.search.formAccessibilityIdentifier)
            .confirmationDialog(
                confirmation?.title ?? "",
                isPresented: Binding(get: { confirmation != nil }, set: { if !$0 { confirmation = nil } }),
                presenting: confirmation
            ) { question in
                Button(question.confirmTitle, role: .destructive) { _ = try? browser.core.send(question.intent) }
                Button("Cancel", role: .cancel) {}
            } message: { question in
                Text(question.message)
            }
        } else {
            BrowserSearchSettingsPane(browser: browser)
        }
    }
}
