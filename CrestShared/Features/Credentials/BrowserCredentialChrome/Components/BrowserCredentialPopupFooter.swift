import SwiftUI

/// The foot of a fill popup: the way into the Space's passwords in Settings,
/// and on a shell with a keyboard, the keys that work the popup.
struct BrowserCredentialPopupFooter: View {
    // MARK: - Variables

    let title: LocalizedStringResource
    let metrics: BrowserCredentialPromptMetrics
    /// Whether the popup has a row the keys can choose, so the hints apply.
    var hasRows = true
    let open: (() -> Void)?
    var dismiss: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: BrowserCredentialPromptMetrics.contentSpacing) {
            Divider()
            HStack(spacing: BrowserCredentialPromptMetrics.contentSpacing) {
                if let open {
                    settingsButton(open)
                } else {
                    Spacer(minLength: 0)
                }
                if let dismiss {
                    closeButton(dismiss)
                }
            }
        }
    }

    // MARK: - Actions - Drawing

    private func settingsButton(_ open: @escaping () -> Void) -> some View {
        Button(action: open) {
            HStack(spacing: BrowserCredentialPromptMetrics.suggestionRowSpacing) {
                Image(systemName: "key")
                    .foregroundStyle(.secondary)
                Text(title)
                    .foregroundStyle(.secondary)
                Spacer(minLength: BrowserCredentialPromptMetrics.suggestionRowSpacerLength)
                if metrics.showsKeyHints, hasRows {
                    Text(verbatim: "↑↓  ⏎")
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .font(.caption)
            .padding(.horizontal, metrics.suggestionRowHighlightBleed)
            .padding(.vertical, metrics.suggestionRowVerticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(
            BrowserCredentialPopupRowStyle(
                isSelected: false,
                highlightCornerRadius: metrics.suggestionRowHighlightCornerRadius
            )
        )
        .padding(.horizontal, -metrics.suggestionRowHighlightBleed)
    }

    private func closeButton(_ dismiss: @escaping () -> Void) -> some View {
        Button("Close", systemImage: "xmark", action: dismiss)
            .labelStyle(.iconOnly)
            .font(.caption.weight(.semibold))
            .buttonStyle(
                CrestChromeButtonStyle(
                    controlSize: CGSize(width: metrics.closeControlSize, height: metrics.closeControlSize),
                    tint: .secondary
                )
            )
    }
}
