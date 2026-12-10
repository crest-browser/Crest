import SwiftUI

/// The core's two Appearance pages in one Apple form, the second behind its
/// existing inline disclosure.
struct BrowserSettingsAppearanceGroups: View {
    // MARK: - Variables

    let browser: BrowserStore
    let space: BrowserSpaceAppearance?
    let showsInlinePreviews: Bool
    @Binding var showsMore: Bool

    @State private var primary: BrowserSettingsPagePresenter
    @State private var more: BrowserSettingsPagePresenter
    private let requested = BrowserSettingsRequestedTarget()
    @Environment(\.browserSettingsUsesLiveSidebar) private var usesLiveSidebar
    @Environment(\.browserTabPreviewHosting) private var previewHosting

    // MARK: - Initializers

    init(browser: BrowserStore, space: BrowserSpaceAppearance?, showsInlinePreviews: Bool, showsMore: Binding<Bool>) {
        self.browser = browser
        self.space = space
        self.showsInlinePreviews = showsInlinePreviews
        _showsMore = showsMore
        _primary = State(
            initialValue: BrowserSettingsPagePresenter(
                core: browser.core,
                question: SettingsPageContent(
                    destination: .lookAndFeel, workspaceID: browser.family.workspaceID,
                    systemFeatures: [], windowID: browser.windowID
                )
            ))
        _more = State(
            initialValue: BrowserSettingsPagePresenter(
                core: browser.core,
                question: SettingsPageContent(
                    destination: .moreCustomization, workspaceID: browser.family.workspaceID,
                    systemFeatures: [], windowID: browser.windowID
                )
            ))
    }

    // MARK: - Actions - Drawing

    var body: some View {
        BrowserSettingsPane(.lookAndFeel, hidden: hiddenMore) { groups }
    }

    /// More Customization's sections, which a link to one of their rows
    /// shows. The page decides this outside the form, which draws only the
    /// rows in view and so might never draw the header far below.
    private var hiddenMore: BrowserSettingsTargetPage.Hidden {
        BrowserSettingsTargetPage.Hidden(
            isShown: showsMore, holds: { owner(of: $0) === more }, show: { showsMore = true })
    }

    @ViewBuilder
    private var groups: some View {
        ForEach(primarySections, id: \.section) { section in
            if section.section == .moreCustomization {
                // A link to the header, or to More Customization itself,
                // scrolls to it and opens what it discloses.
                BrowserMoreCustomizationHeader(isExpanded: $showsMore)
                    .browserSettingsTargetScroll(.moreCustomization, rows: [])
                    .onChange(of: requested.target, initial: true) { _, target in
                        if target?.section == .moreCustomization { showsMore = true }
                    }
            } else {
                primaryGroup(section)
                    .browserSettingsTargetScroll(
                        section.section, rows: drawsCoreRows(section.section) ? section.rows.map(\.item) : nil,
                        claims: { $0.section == section.section && owner(of: $0) === primary }
                    )
            }
        }
        if showsMore {
            ForEach(more.content?.sections ?? [], id: \.section) { section in
                group(section, presenter: more)
                    .browserSettingsTargetScroll(
                        section.section, rows: section.rows.map(\.item),
                        claims: { $0.section == section.section && owner(of: $0) === more }, isHidden: true
                    )
            }
        }
        if primary.content?.sections.contains(where: { $0.section == .lookAndFeelReset }) == true {
            BrowserPlatformLookAndFeelResetSection(resetAppearance: {
                primary.send(ResetDeviceAppearance())
            })
        }
    }

    private var primarySections: [SettingsPageSection] {
        var sections = (primary.content?.sections ?? []).filter {
            ![SettingsSection.lookAndFeelPreview, .lookAndFeelReset].contains($0.section)
        }
        if !usesLiveSidebar,
            let pageIndex = sections.firstIndex(where: { $0.section == .page }),
            let windowIndex = sections.firstIndex(where: { $0.section == .window }),
            pageIndex > windowIndex
        {
            let page = sections.remove(at: pageIndex)
            sections.insert(page, at: windowIndex + 1)
        }
        if previewHosting == nil {
            sections.removeAll { [.hoverPreviews, .holdPreviews].contains($0.section) }
        }
        return sections
    }

    @ViewBuilder
    private func primaryGroup(_ section: SettingsPageSection) -> some View {
        switch section.section {
        case .addressBar:
            BrowserPlatformAddressBarSettingsSection()
        case .spaceIcons:
            BrowserSpaceIconsAppearanceGroup()
                .environment(\.browserAppearanceSettingFilter, .page)
        case .appIcon:
            BrowserPlatformAppIconSettingsSection()
        default:
            group(section, presenter: primary)
        }
    }

    /// Whether `primaryGroup` draws `section`'s rows from the core, each with
    /// the anchor and Copy Link a link's row needs, rather than its own; a
    /// link reaches the rows a section draws itself only as far as their
    /// section.
    private func drawsCoreRows(_ section: SettingsSection) -> Bool {
        ![.addressBar, .spaceIcons, .appIcon].contains(section)
    }

    /// Which of the two pages answers `target`, since several sections
    /// appear on both: the one whose section holds the target's row, else
    /// the page the link named, else the first that draws the section.
    private func owner(of target: BrowserSettingsTarget) -> BrowserSettingsPagePresenter? {
        let primaryPage = (primary, primarySections)
        let morePage = (more, more.content?.sections ?? [])
        let pages = target.page == .moreCustomization ? [morePage, primaryPage] : [primaryPage, morePage]
        let holders = pages.compactMap { presenter, sections in
            sections.first { $0.section == target.section }.map { (presenter, $0) }
        }
        let holdingRow = target.item.flatMap { item in
            holders.first { _, section in section.rows.contains { $0.item == item } }
        }
        return (holdingRow ?? holders.first)?.0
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
                    surfaces: BrowserSettingsSurfaceViews(appearanceAccentView: accent),
                    openDestination: { _ in }, openSpace: nil, isAppearanceRow: true,
                    link: BrowserSettingsControlView.Link(
                        destination: presenter === more ? .moreCustomization : .lookAndFeel, section: section.section)
                )
                .id(row.item)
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
            fallback: space?.branding.primaryColor ?? SpaceBranding.fallbackColor,
            identifier: "follows-space-accent"
        )
    }
}
