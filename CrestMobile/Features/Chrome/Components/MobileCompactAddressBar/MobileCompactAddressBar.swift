import SwiftUI

struct MobileCompactAddressBar: View {
    let browser: BrowserStore
    @Binding var text: String
    @Binding var isEditing: Bool
    let isSecure: Bool
    let progress: Double
    let isLoading: Bool
    let pageActions: MobileSelectedPageActionPort?
    let downloadsAccess: MobileDownloadsMenuAccess?
    let hideToolbar: (() -> Void)?
    let reloadOrStop: (() -> Void)?
    let transition: MobileCompactChromeTransition
    let transitionEnded: (CGSize) -> Void
    let beginNewTab: () -> Void
    let submit: () -> Void
    /// Moves to the tab before or after the shown one, which VoiceOver offers
    /// as actions on the address. Nil where the bar walks no tabs.
    var stepTab: ((AdjacentDirection) -> Void)?
    /// Opens the command palette over the bar, which a tap on the address
    /// does; without it the address edits in place.
    var openPalette: (() -> Void)?
    /// Whether the palette grown out of the bar shows, its input line in the
    /// bar's place.
    var isPaletteShown = false
    /// The namespace in which the palette grows out of the bar.
    var commandSurfaceNamespace: Namespace.ID?
    var commandPaletteHandoff = BrowserCommandPaletteHandoff.neither

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        HStack(spacing: MobileCompactAddressBarLayout.itemSpacing) {
            // The address keeps its place in the bar either way, so editing
            // it never makes a new field.
            if swapsForLeftHand {
                reloadOrClearControl
                savePasswordButton
            } else {
                pageControls
            }
            addressContent
            if swapsForLeftHand {
                pageControls
            } else {
                savePasswordButton
                reloadOrClearControl
            }
        }
        .animation(
            reduceMotion
                ? .easeOut(duration: 0.18)
                : offersTranslation ? .spring(duration: 0.42, bounce: 0.08) : .easeOut(duration: 0.16),
            value: offersTranslation
        )
        .padding(.horizontal, MobileCompactAddressBarLayout.horizontalPadding)
        .frame(maxWidth: .infinity, minHeight: MobileCompactAddressBarLayout.minimumHeight)
        .contentShape(.capsule)
        .background {
            fieldShape
                .fill(.tint.opacity(isLoading ? BrowserSidebarAddressFieldMetrics.loadingFillOpacity : 0))
                .scaleEffect(x: loadingProgress, anchor: .leading)
                .mask(fieldShape)
                .animation(
                    CrestMotion.loadingProgress.unlessReducingMotion(reduceMotion),
                    value: loadingProgress
                )
        }
        // The palette grown out of the bar takes its place. The bar's glass
        // container draws the glass, so the glass itself steps aside rather
        // than fading with the bar's contents.
        .animation(commandPaletteHandoff.fieldAnimation.unlessReducingMotion(reduceMotion)) {
            $0.opacity(isPaletteShown ? 0 : 1)
        }
        .glassEffect(isPaletteShown ? .identity : .regular.interactive(), in: fieldShape)
        .anchorPreference(key: MobileCompactCommandPaletteLayer.FieldAnchor.self, value: .bounds) { $0 }
        .background { commandPaletteAnchor }
        .allowsHitTesting(!isPaletteShown)
        .accessibilityHidden(isPaletteShown)
        .modifier(
            MobileCompactChromeTransitionModifier(
                transition: transition,
                transitionEnded: transitionEnded
            )
        )
    }

    /// The page's menu and Translate, or, while the address is edited or no
    /// page can take actions, the lock or the search glyph.
    @ViewBuilder
    private var pageControls: some View {
        if let pageActions, pageActions.isAvailable, !isEditing {
            HStack(spacing: 0) {
                if swapsForLeftHand {
                    translationMenu(pageActions)
                    pageActionsMenu(pageActions)
                } else {
                    pageActionsMenu(pageActions)
                    translationMenu(pageActions)
                }
            }
        } else {
            Image(systemName: isSecure ? "lock.fill" : "magnifyingglass")
                .font(CrestTypography.compactControlGlyph)
                .foregroundStyle(.secondary)
                .frame(width: MobileCompactAddressBarLayout.leadingGlyphWidth)
                .accessibilityHidden(true)
        }
    }

    private func pageActionsMenu(_ pageActions: MobileSelectedPageActionPort) -> some View {
        MobilePageActionsMenu(
            browser: browser,
            pages: pageActions,
            systemImage: "ellipsis.circle",
            downloadsAccess: downloadsAccess,
            hideToolbar: hideToolbar,
            controlSize: MobileCompactAddressBarLayout.pageActionsControlSize
        )
    }

    /// Translate, which grows out from beside the page's menu once the page
    /// offers translation.
    @ViewBuilder
    private func translationMenu(_ pageActions: MobileSelectedPageActionPort) -> some View {
        if let page = pageActions.activePage {
            BrowserTranslationMenu(translation: page.translation)
                .gesture(MobileTranslationLongPressGesture(action: page.translation.start))
                .accessibilityHint("Tap for options. Touch and hold to translate now.")
                .frame(width: MobileCompactAddressBarLayout.translationControlWidth)
                .scaleEffect(offersTranslation || reduceMotion ? 1 : 0.4)
                .offset(x: translationOffset, y: offersTranslation || reduceMotion ? 0 : 3)
                .opacity(offersTranslation ? 1 : 0)
                .padding(swapsForLeftHand ? .trailing : .leading, MobileCompactAddressBarLayout.translationLeadingGap)
                .frame(
                    width: offersTranslation ? MobileCompactAddressBarLayout.translationSlotWidth : 0,
                    alignment: swapsForLeftHand ? .trailing : .leading
                )
                .allowsHitTesting(offersTranslation)
                .accessibilityHidden(!offersTranslation)
                .zIndex(1)
        }
    }

    private var addressContent: some View {
        BrowserAddressContent(
            text: $text,
            isEditing: $isEditing,
            displayAddress: pageActions?.activePage?.live.displayAddress ?? browser.shownTab?.displayAddress,
            activate: openPalette,
            longPressAction: beginNewTab,
            display: BrowserDeviceAppearanceStore.shared.address.display,
            submit: submit
        )
        .modifier(MobileTabStepActions(step: isEditing ? nil : stepTab))
    }

    @ViewBuilder
    private var savePasswordButton: some View {
        if !isEditing, let page = pageActions?.activePage, page.credentialHeldSaveCandidate != nil {
            // The password the person answered Not Now to, still theirs
            // to save while the page stays on its site.
            Button("Save Password", systemImage: "key.fill", action: page.reofferCredentialSaveCandidate)
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .frame(
                    width: MobileCompactAddressBarLayout.clearControlSize.width,
                    height: MobileCompactAddressBarLayout.clearControlSize.height
                )
                .transition(.opacity.combined(with: .scale(scale: CrestMotion.entranceScale)))
                .accessibilityIdentifier("browser-address-save-password")
        }
    }

    /// Clear while the address is edited, and otherwise Reload or Stop.
    @ViewBuilder
    private var reloadOrClearControl: some View {
        if isEditing, !text.isEmpty {
            Button("Clear", systemImage: "xmark.circle.fill") { text = "" }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.tertiary)
                .frame(
                    width: MobileCompactAddressBarLayout.clearControlSize.width,
                    height: MobileCompactAddressBarLayout.clearControlSize.height)
        } else if reloadOrStop != nil {
            BrowserReloadControl(
                isLoading: isLoading,
                isDeveloperMode: pageActions?.activeURL?.isLocalDevelopmentAddress == true,
                reloadOrStop: performReloadOrStop,
                reload: performReload,
                reloadFromOrigin: performReloadFromOrigin,
                clearCookiesAndReload: clearCookiesAndReload,
                isEnabled: pageActions?.isAvailable == true,
                reloadControlSize: MobileCompactAddressBarLayout.reloadControlSize,
                menuControlSize: MobileCompactAddressBarLayout.reloadMenuControlSize
            )
            .buttonStyle(.plain)
        }
    }

    /// Whether Left-handed layout puts Reload and Save Password on the left
    /// and Translate and the page's menu on the right. While the address is
    /// edited the bar keeps its usual order, with Clear after the text.
    private var swapsForLeftHand: Bool {
        !isEditing && BrowserLeftHandedArea.addressBarButtons.isSwapped(in: layoutDirection)
    }

    /// The bar's frame, carrying the palette's identity while the bar holds
    /// it, so the palette's surface grows out of the bar's glass.
    @ViewBuilder
    private var commandPaletteAnchor: some View {
        if commandPaletteHandoff.fieldHoldsMorph, let commandSurfaceNamespace, let space = browser.shownSpace {
            Color.clear.matchedGeometryEffect(
                id: BrowserCommandSurfaceMorph.commandPalette(spaceID: space.id),
                in: commandSurfaceNamespace,
                properties: .frame,
                anchor: .center,
                isSource: true
            )
        }
    }

    private var offersTranslation: Bool {
        pageActions?.activePage.map { $0.translation.isOffered && !$0.readerModeState.isActive } ?? false
    }

    private var translationOffset: CGFloat {
        guard !offersTranslation, !reduceMotion else { return 0 }
        // Keep the native menu alive before detection, so its construction does
        // not interrupt the animation from the neighboring Page Actions button.
        // It comes from the page's menu, which Left-handed layout puts after it.
        let distance = MobileCompactAddressBarLayout.pageActionsControlSize.width / 2 + 8 + 22
        return (layoutDirection == .leftToRight) != swapsForLeftHand ? -distance : distance
    }

    private var loadingProgress: CGFloat {
        isLoading ? CGFloat(min(max(progress, 0.04), 1)) : 0
    }

    private var fieldShape: Capsule {
        Capsule()
    }

    private func performReloadOrStop() {
        reloadOrStop?()
    }

    private func performReload() {
        if let pageActions {
            pageActions.reload()
        } else {
            reloadOrStop?()
        }
    }

    private func performReloadFromOrigin() {
        pageActions?.reloadFromOrigin()
    }

    private func clearCookiesAndReload() async {
        await pageActions?.clearSiteData(.siteData)
    }
}
