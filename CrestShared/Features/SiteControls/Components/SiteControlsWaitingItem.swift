import SwiftUI

/// What waits on the person, under the actions: a permission request with
/// Deny and Allow, a blocked pop-up with Allow, or Developer Mode with Turn
/// Off. It is there only while something waits, on the same surface as the
/// tiles around it.
struct SiteControlsWaitingItem: View {
    // MARK: - Types

    /// One item, whatever waits: its words and its buttons.
    @MainActor
    struct Content {
        let symbol: String
        let title: Text
        let detail: Text
        var deny: Button?
        var primary: Button?
        let identifier: String
        var rememberLabel: String?

        /// A button the item offers.
        struct Button {
            let title: String
            /// Whether the button is the one Crest blue marks, as Allow is.
            var isPrimary = true
            let accessibilityLabel: Text
            var accessibilityHint: Text?
            var identifier: String?
            let action: @MainActor () -> Void
        }

        /// What waits on the person for `model`'s page, the most urgent
        /// first, or nil while nothing does.
        init?(model: SiteControlsModel) {
            if let request = model.page.sitePermissionRequests.current {
                self.init(permission: request, model: model)
            } else if let notice = model.page.blockedPopupNotice {
                self.init(popup: notice, model: model)
            } else if let developerMode = model.platform.developerMode {
                self.init(developerMode: developerMode)
            } else {
                return nil
            }
        }

        private init(permission request: BrowserPagePermissionController.Request, model: SiteControlsModel) {
            let site = request.origin.displayName
            let permission = String(localized: request.permission.title)
            let prompt = request.promptID.flatMap(model.page.corePage.promptSurface)
            let prepared: AnchoredPermissionPrompt?
            if case .anchoredPermissionPrompt(let permission) = prompt {
                prepared = permission
            } else {
                prepared = nil
            }
            let display = prepared?.display
            let allow = display?.actions.first { $0.move.permissionGrant == true }
            let decline = display?.actions.first { $0.move.permissionGrant == false }
            symbol = prepared?.symbol ?? request.permission.symbol
            title = Text(verbatim: display?.title ?? String(localized: request.permission.question))
            let fallbackDetail =
                request.origin == request.topLevelOrigin
                ? site : PromptLabel.permissionFrame.formatted(site, request.topLevelOrigin.displayName)
            detail = Text(verbatim: display?.paragraphs.first ?? fallbackDetail)
            deny = Button(
                title: decline?.title ?? String(localized: PromptLabel.deny.text), isPrimary: false,
                accessibilityLabel: Text(
                    verbatim: decline?.accessibilityTitle ?? PromptLabel.denyPermission.formatted(site, permission)),
                identifier: "site-permission-deny"
            ) { model.answer(request, allows: false) }
            primary = Button(
                title: allow?.title ?? String(localized: PromptLabel.allow.text),
                accessibilityLabel: Text(
                    verbatim: allow?.accessibilityTitle ?? PromptLabel.allowPermission.formatted(site, permission)),
                identifier: "site-permission-allow"
            ) { model.answer(request, allows: true) }
            rememberLabel = prepared?.rememberLabel ?? PromptLabel.rememberPermission.formatted(request.spaceName)
            identifier = "site-permission-request"
        }

        private init(popup notice: BrowserBlockedPopupNotice, model: SiteControlsModel) {
            let words = try? CrestCore.answer(PopupPresentation(status: notice.status, origin: notice.origin))
            symbol = words?.symbol ?? notice.status.panelSymbol
            title = Text(verbatim: words?.title ?? String(localized: notice.status.heading))
            detail = Text(verbatim: words?.guidance ?? notice.guidance)
            if let words, let title = words.allowTitle, let label = words.allowAccessibilityTitle {
                let document = model.page.blockedPopupState.documentIdentifier
                let space = model.page.spaceID
                primary = Button(
                    title: title, accessibilityLabel: Text(verbatim: label),
                    accessibilityHint: words.allowHint.map { Text(verbatim: $0) },
                    identifier: "allow-blocked-automatic-popups"
                ) {
                    model.page.allowAutomaticPopupsForBlockedSite(
                        shownFor: notice.origin, document: document, space: space)
                }
            }
            identifier = "blocked-popup-site-control-notice"
        }

        private init(developerMode: SiteControlsDeveloperMode) {
            symbol = "hammer"
            title = Text("Developer Mode is on")
            detail =
                developerMode.isAutomatic ? Text("On by itself for this address") : Text("The developer toolbar shows")
            primary = Button(
                title: String(localized: "Turn Off"), isPrimary: false,
                accessibilityLabel: Text("Turn Off Developer Mode"),
                identifier: "site-developer-mode-off", action: developerMode.turnOff)
            identifier = "site-developer-mode"
        }
    }

    // MARK: - Variables

    let model: SiteControlsModel
    let content: Content

    @Environment(\.siteControlsMetrics) private var metrics

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: CrestSpacing.small + 1) {
                Image(systemName: content.symbol)
                    .font(.system(size: metrics.glyphSize, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: metrics.glyphSize + 4)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    content.title
                        .font(metrics.rowFont.weight(.semibold))
                        .lineLimit(1)
                    content.detail
                        .font(metrics.detailFont)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let deny = content.deny {
                    button(deny)
                }
                if let primary = content.primary {
                    button(primary)
                }
            }
            if let rememberLabel = content.rememberLabel {
                Toggle(isOn: Bindable(model).remembersPermission) {
                    Text(verbatim: rememberLabel)
                        .font(metrics.detailFont)
                }
                #if os(macOS)
                    .toggleStyle(.checkbox)
                    .controlSize(.small)
                #endif
                .padding(.leading, metrics.glyphSize + 4 + CrestSpacing.small + 1)
                .accessibilityIdentifier("site-permission-remember")
            }
        }
        .padding(.vertical, 7)
        .padding(.leading, 10)
        .padding(.trailing, CrestSpacing.small)
        .frame(minHeight: metrics.waitingHeight)
        .background(CrestColor.chromeSurface, in: .rect(cornerRadius: CrestRadius.control))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(content.identifier)
    }

    private func button(_ button: Content.Button) -> some View {
        Button(button.title, action: button.action)
            .buttonStyle(button.isPrimary ? CrestButtonStyle.crestPrimary : CrestButtonStyle.crestSecondary)
            .controlSize(.small)
            .fixedSize()
            .accessibilityLabel(button.accessibilityLabel)
            .accessibilityHint(button.accessibilityHint ?? Text(verbatim: ""))
            .accessibilityIdentifier(button.identifier ?? "")
    }
}

extension PromptMove {
    fileprivate var permissionGrant: Bool? {
        switch self {
        case .promptSubmitPermissionMove(let move): move.grants
        case .promptCommitMove, .promptDismissMove, .promptSubmitConsentMove, .promptSubmitSignInMove,
            .promptSubmitTextMove:
            nil
        }
    }
}
