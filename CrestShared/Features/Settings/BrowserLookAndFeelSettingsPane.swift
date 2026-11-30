import SwiftUI

/// Device appearance edits the visible sidebar in a browser tab. Sheets retain
/// detached component previews because their browser is covered.
///
/// The page keeps the choices that change how Crest reads and behaves; the
/// fine tuning waits in More Customization at the end.
struct BrowserLookAndFeelSettingsPane: View {
    let browser: BrowserStore
    var space: BrowserSpaceAppearance? = nil
    @Environment(\.browserSettingsUsesLiveSidebar) private var usesLiveSidebar

    var body: some View {
        if usesLiveSidebar {
            // The page beside the live sidebar changes size as the window
            // border is dragged, so it measures nothing that would rebuild the
            // form on every step.
            form(showsInlinePreviews: false)
                .frame(maxWidth: .infinity)
        } else {
            columns
        }
    }

    /// The pinned preview beside the form where the pane has room for both,
    /// or previews in each group where it does not.
    private var columns: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            HStack(alignment: .top, spacing: 0) {
                if let columns = BrowserLookAndFeelColumns(width: width) {
                    BrowserLookAndFeelPreview(space: space, focus: .window, fillsHeight: true)
                        .frame(width: columns.preview)
                        .padding(.leading, BrowserLookAndFeelColumns.previewLeadingPadding)
                        .padding(.vertical, CrestSpacing.extraLarge)
                    form(showsInlinePreviews: false)
                        .frame(width: columns.form)
                } else {
                    form(showsInlinePreviews: true)
                }
            }
            .frame(width: width, alignment: .leading)
        }
    }

    private func form(showsInlinePreviews: Bool) -> some View {
        BrowserSettingsPane(.lookAndFeel) {
            // The phone and tablet keep the address where their layout puts
            // it, so only the Mac offers to move it.
            #if os(macOS)
                BrowserSettingsSectionSlot(.addressBar) { BrowserPlatformAddressBarSettingsSection() }
            #endif
            groups(.page, showsInlinePreviews: showsInlinePreviews)
            BrowserSettingsSectionSlot(.appIcon) { BrowserPlatformAppIconSettingsSection() }
            BrowserSettingsDisclosureRegion(.moreCustomization, under: .moreCustomization) { isExpanded in
                BrowserMoreCustomizationHeader(isExpanded: isExpanded)
            } content: {
                groups(.inside(.moreCustomization), showsInlinePreviews: showsInlinePreviews)
            }
            BrowserSettingsSectionSlot(.resetAppearance) { BrowserPlatformLookAndFeelResetSection() }
        }
    }

    /// Every group whose rows may wait in More Customization, each showing
    /// the rows `filter`'s part of the page keeps, which the page or the
    /// region around it sets. A search result scrolls to whichever copy of a
    /// group holds the row it found.
    private func groups(
        _ filter: BrowserSettingsRowFilter, showsInlinePreviews: Bool
    ) -> BrowserSettingsSectionList<some View> {
        BrowserSettingsSectionList {
            // A group with no rows for this part of the page stays out of the
            // form here, as an empty section would add a gap. On the page
            // itself, where search results scroll to them, both always show.
            if BrowserSpaceIconsAppearanceGroup.hasRows(in: filter) {
                BrowserSettingsSectionSlot(.spaceIcons) {
                    BrowserSpaceIconsAppearanceGroup()
                }
            }
            BrowserSettingsSectionSlot(.windowAppearance) {
                BrowserPlatformAppearanceSettingsSection(space: space, showsPreview: showsInlinePreviews)
            }
            if !usesLiveSidebar, BrowserDefaultPageZoomSettingsSection.hasRows(in: filter) {
                BrowserSettingsSectionSlot(.pageZoom) {
                    BrowserDefaultPageZoomSettingsSection(
                        preferences: .shared, space: space, showsPreview: showsInlinePreviews
                    )
                }
            }
            BrowserSettingsSectionSlot(.tabAppearance) {
                BrowserTabAppearanceGroup(space: space, showsPreview: showsInlinePreviews)
            }
            BrowserSettingsSectionSlot(.tabStatus) {
                BrowserTabStatusAppearanceGroup()
            }
            BrowserSettingsSectionSlot(.addressAppearance) {
                BrowserAddressAppearanceGroup(
                    space: space, showsPreview: showsInlinePreviews, links: browser.linkPreferences
                )
            }
            BrowserSettingsSectionSlot(.folderAppearance) {
                BrowserFolderAppearanceGroup(space: space, showsPreview: showsInlinePreviews)
            }
            BrowserSettingsSectionSlot(.groupAppearance) {
                BrowserGroupAppearanceGroup()
            }
            BrowserSettingsSectionSlot(.hoverPreviews) {
                BrowserHoverPreviewAppearanceGroup()
            }
            if usesLiveSidebar, BrowserDefaultPageZoomSettingsSection.hasRows(in: filter) {
                BrowserSettingsSectionSlot(.pageZoom) {
                    BrowserDefaultPageZoomSettingsSection(preferences: .shared, space: space, showsPreview: false)
                }
            }
        }
    }
}
