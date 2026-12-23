import SwiftUI

/// What a site asks for, over its own page: the words and choices Site
/// Controls ask with, on the panel the page's other prompts use.
struct BrowserPagePermissionCard: View {
    // MARK: - Variables

    let request: BrowserPagePermissionController.Request
    let page: BrowserPage

    @State private var remembers = true

    // MARK: - Actions - Presentation

    var body: some View {
        let content = content
        BrowserCredentialPromptSurface(
            accessibilityLabel: content.title,
            accessibilityIdentifier: content.identifier,
            width: .bounded(BrowserWebPageSurfaceMetrics.permissionCardWidth),
            metrics: .pointer
        ) {
            VStack(alignment: .leading, spacing: BrowserWebPageSurfaceMetrics.permissionCardSpacing) {
                HStack(alignment: .top, spacing: BrowserWebPageSurfaceMetrics.permissionCardSpacing) {
                    CrestIconTile(
                        systemImage: content.symbol, color: CrestBrandTheme.accent,
                        size: BrowserWebPageSurfaceMetrics.permissionCardIconSize,
                        symbolSize: BrowserWebPageSurfaceMetrics.permissionCardSymbolSize)
                    VStack(alignment: .leading, spacing: 1) {
                        content.title
                            .font(CrestTypography.display(15, relativeTo: .headline))
                            .fixedSize(horizontal: false, vertical: true)
                        content.detail
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .truncationMode(.middle)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack(spacing: CrestSpacing.small) {
                    if let label = content.rememberLabel {
                        Toggle(isOn: $remembers) { Text(verbatim: label) }
                            .toggleStyle(.checkbox)
                            .accessibilityIdentifier("site-permission-remember")
                    }
                    Spacer(minLength: 0)
                    if let deny = content.deny { SiteControlsWaitingButton(button: deny) }
                    if let allow = content.primary { SiteControlsWaitingButton(button: allow) }
                }
                .controlSize(.small)
            }
        }
        .onAppear { AccessibilityNotification.Announcement(content.announcement).post() }
    }

    private var content: SiteControlsWaitingItem.Content {
        SiteControlsWaitingItem.Content(permission: request, page: page) { allows in
            page.sitePermissionRequests.answer(request, allows: allows, remembers: remembers)
        }
    }
}
