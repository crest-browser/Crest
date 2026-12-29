import SwiftUI

/// What a private session tells the reader it is not keeping.
struct BrowserStartPagePrivateBrowsingNotice: View {
    let spacing: CGFloat

    var body: some View {
        VStack(spacing: spacing) {
            Label(
                "Private Browsing",
                systemImage: BrowserCommand.newPrivateWindow.symbol
            )
            .font(.headline)
            .foregroundStyle(.primary)
            #if os(macOS)
                Text(
                    "Crest does not save this session or use Crest Passwords. Each Private window keeps its own cookies and logins in memory until it closes."
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            #else
                Text(
                    "Crest does not save this session or use Crest Passwords. Website data stays in memory only."
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            #endif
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
