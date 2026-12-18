import SwiftUI

/// What a private session tells the reader it is not keeping.
struct BrowserStartPagePrivateBrowsingNotice: View {
    let spacing: CGFloat

    var body: some View {
        VStack(spacing: spacing) {
            Label(
                "Private Browsing",
                systemImage: ShortcutCommand.newPrivateWindow.symbol
            )
            .font(.headline)
            .foregroundStyle(.primary)
            Text(
                "Crest does not save this session or use Crest Passwords. Each Private window keeps its own cookies and logins in memory until it closes."
            )
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("private-browsing-notice")
    }
}

#if DEBUG
    #Preview("Component") {
        BrowserStartPagePrivateBrowsingNotice(spacing: 6).padding().frame(width: 360)
    }
#endif
