import SwiftUI

/// The page as the layout editor shows it, resting behind the chrome: the
/// shown tab's icon and title, and what the editor says.
struct BrowserLayoutEditorPageCard: View {
    // MARK: - Variables

    let model: BrowserRootModel
    let session: BrowserLayoutEditorSession

    // MARK: - Actions - Presentation

    var body: some View {
        RoundedRectangle(cornerRadius: BrowserChromeLayout.pageCornerRadius, style: .continuous)
            .fill(CrestBrandTheme.surface)
            .overlay {
                VStack(spacing: 10) {
                    if let space = model.browser.shownSpace, model.spaceAccess.isLocked(space) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(.secondary)
                    } else if let tab = model.browser.shownTab, let space = model.browser.shownSpace {
                        TabStateFaviconView(
                            tab: tab, favicons: model.browser.core.state.favicons, profileID: space.profileID,
                            size: 32)
                        Text(verbatim: tab.title)
                            .font(.title3.weight(.medium))
                            .lineLimit(1)
                    }
                    Text(caption)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(32)
                .frame(maxWidth: 420)
            }
            .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
            .scaleEffect(0.985)
    }

    private var caption: LocalizedStringResource {
        if session.shown?.isReadOnly == true {
            return "A newer version of Crest arranged this layout, so it can’t be changed here."
        }
        if !session.takesChanges {
            return "This layout can’t be changed any more."
        }
        return "Drag pieces to move them, or onto an edge of the page to start a bar or a side."
    }
}
