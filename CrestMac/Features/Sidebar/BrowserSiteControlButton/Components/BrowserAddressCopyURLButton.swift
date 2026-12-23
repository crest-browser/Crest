import SwiftUI

/// Copy Link where the layout puts it in the address field: it copies the
/// page's cleaned link, and waits while the page has none to copy.
struct BrowserAddressCopyURLButton: View {
    let page: BrowserPage
    /// What the button says as the pointer rests on it.
    let help: String

    var body: some View {
        Button(action: copy) {
            Image(systemName: "link")
                .font(
                    .system(
                        size: BrowserTabTrailingControlMetrics.pointer.glyphSize,
                        weight: .medium
                    )
                )
                .frame(
                    width: BrowserSiteControlMetrics.triggerSize.width,
                    height: BrowserSiteControlMetrics.triggerSize.height
                )
                .contentShape(.rect)
        }
        .buttonStyle(
            CrestChromeButtonStyle(
                controlSize: BrowserSiteControlMetrics.triggerSize
            )
        )
        .foregroundStyle(.secondary)
        .disabled(page.live.documentURL == nil)
        .accessibilityLabel(Text(BrowserLayoutPart(.copyPageLink).title))
        .accessibilityIdentifier("browser-address-copy-url")
        .help(Text(verbatim: help))
    }

    private func copy() {
        guard page.copyPageLink() else { return }
        BrowserNoticeCenter.shared.post(.urlCopied)
    }
}
