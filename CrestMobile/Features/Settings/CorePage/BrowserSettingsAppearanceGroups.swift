import SwiftUI

/// The core's two Appearance pages in the Apple form's existing inline disclosure.
struct BrowserSettingsAppearanceGroups: View {
    // MARK: - Variables

    private let core: CrestCore
    let space: BrowserSpaceAppearance?
    let showsInlinePreviews: Bool
    @Binding var showsMore: Bool

    @State private var primary: BrowserSettingsPagePresenter
    @State private var more: BrowserSettingsPagePresenter

    // MARK: - Initializers

    init(
        browser: BrowserStore, space: BrowserSpaceAppearance?, coversWindow: Bool, showsInlinePreviews: Bool,
        showsMore: Binding<Bool>
    ) {
        core = browser.core
        self.space = space
        self.showsInlinePreviews = showsInlinePreviews
        _showsMore = showsMore
        _primary = State(
            initialValue: BrowserSettingsPagePresenter(
                core: browser.core,
                question: SettingsPageContent(
                    destination: .lookAndFeel, workspaceID: browser.family.workspaceID,
                    systemFeatures: UIDevice.current.userInterfaceIdiom == .phone ? [.fieldZoom] : [],
                    windowID: browser.windowID, coversWindow: coversWindow
                )
            ))
        _more = State(
            initialValue: BrowserSettingsPagePresenter(
                core: browser.core,
                question: SettingsPageContent(
                    destination: .moreCustomization, workspaceID: browser.family.workspaceID,
                    systemFeatures: [], windowID: browser.windowID, coversWindow: coversWindow
                )
            ))
    }

    // MARK: - Actions - Drawing

    /// The groups in the core's order. Those that only this system can draw
    /// whole supply their own frame.
    var body: some View {
        ForEach(primary.content?.sections ?? [], id: \.section) { section in
            switch section.section {
            case .layout:
                BrowserPlatformLayoutSettingsSection(core: core)
            case .appIcon:
                BrowserPlatformAppIconSettingsSection()
            case .moreCustomization:
                BrowserMoreCustomizationHeader(isExpanded: $showsMore)
                if showsMore {
                    ForEach(more.content?.sections ?? [], id: \.section) { section in
                        group(section, presenter: more)
                    }
                }
            case .lookAndFeelReset:
                BrowserPlatformLookAndFeelResetSection(resetAppearance: {
                    primary.send(ResetDeviceAppearance())
                })
            default:
                group(section, presenter: primary)
            }
        }
    }

    private func group(_ section: SettingsPageSection, presenter: BrowserSettingsPagePresenter) -> some View {
        let title = LocalizedStringKey(section.title ?? "")
        return CrestSettingsGroup(
            title,
            settings: [
                CrestResettableSetting(title: title, isDefault: section.reset == nil) {
                    if let reset = section.reset { presenter.commit(reset) }
                }
            ],
            footnote: section.footer.map { LocalizedStringKey($0) }
        ) {
            if showsInlinePreviews, let focus = previewFocus(section.section) {
                BrowserLookAndFeelPreview(space: space, focus: focus)
            }
        } content: {
            ForEach(section.rows, id: \.item) { row in
                BrowserSettingsControlView(
                    row: row, presenter: presenter,
                    surfaces: BrowserSettingsSurfaceViews(paint: space?.look.paint, appearanceAccentView: accent)
                )
            }
        }
    }

    private func previewFocus(_ section: SettingsSection) -> BrowserLookAndFeelPreviewFocus? {
        let previews: [SettingsSection: BrowserLookAndFeelPreviewFocus] = [
            .window: .window, .page: .page, .tabsAndPins: .tabs, .addressField: .addressField, .folders: .folders,
        ]
        return previews[section]
    }

    private var accent: BrowserAppearanceAccentRow {
        let appearance = BrowserDeviceAppearanceStore.shared
        let color = Binding<BrandColor?>(
            get: { appearance.tabs.color ?? appearance.address.color },
            set: { primary.send(SetAppearanceAccent(value: $0)) }
        )
        return BrowserAppearanceAccentRow(
            color: CrestSettingValue(color),
            fallback: space?.look.paint.primary ?? SpaceBranding.fallbackColor,
            identifier: "follows-space-accent"
        )
    }
}
