import SwiftUI

/// Device appearance edits the visible sidebar in a browser tab. Sheets retain
/// detached component previews because their browser is covered.
///
/// The page keeps the choices that change how Crest reads and behaves; the
/// fine tuning waits in More Customization at the end.
struct BrowserLookAndFeelSettingsPane: View {
    let browser: BrowserStore
    var space: BrowserSpaceAppearance? = nil
    @Environment(\.browserSettingsUsesLiveSidebar) private var usesLiveSidebar
    @State private var showsMore = false

    var body: some View {
        if usesLiveSidebar {
            // The page beside the live sidebar changes size as the window
            // border is dragged, so it measures nothing that would rebuild the
            // form on every step.
            form(showsInlinePreviews: false)
                .frame(maxWidth: .infinity)
        } else {
            BrowserLookAndFeelPreviewLayout(space: space) { inline in
                form(showsInlinePreviews: inline)
            }
        }
    }

    private func form(showsInlinePreviews: Bool) -> some View {
        BrowserSettingsPane(.lookAndFeel) {
            BrowserSettingsAppearanceGroups(
                browser: browser, space: space, coversWindow: !usesLiveSidebar,
                showsInlinePreviews: showsInlinePreviews, showsMore: $showsMore
            )
        }
    }
}
