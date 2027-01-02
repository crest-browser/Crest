import SwiftUI

/// One Space of the browser setup builds, in the order a person shapes it:
/// its name, then the templates, each a full set of icon and colors, then
/// the colors that refine it, its Background and Accent wells and presets,
/// then its icon on its own, a crest in the Space's colors or a plain symbol
/// or emoji, which never changes the colors. The preview shows every change
/// as it is made. Your Space, the person's first Space, is this page under
/// the step's name.
struct BrowserSetupSpacePage: View {
    // MARK: - Variables

    @Binding var customization: SpaceCustomization
    /// The page's name, or nil to name it after the Space.
    var title: LocalizedStringResource?
    /// The Space as its icon shows it, large above its name, for a page with
    /// no preview beside it to show it.
    var icon: BrowserSpaceIdentity?
    /// Shows the Space as Crest will, beside its icon, for a page with no
    /// preview beside it.
    var preview: (() -> Void)?

    // MARK: - Actions - Drawing

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $customization.name)
                    .accessibilityIdentifier("setup-space-name")
            } header: {
                heading
            }
            .browserSetupRaisedRows()
            Section {
                BrowserSpaceTemplatePicker(branding: $customization.branding)
            } header: {
                CrestSettingsSectionHeading(title: "Templates")
            } footer: {
                Text("A template sets the icon and colors together.")
            }
            .browserSetupRaisedRows()
            Section {
                BrowserSpaceColorWells(branding: $customization.branding)
                BrowserSpacePalettePicker(branding: $customization.branding)
            } header: {
                CrestSettingsSectionHeading(title: "Colors")
            }
            .browserSetupRaisedRows()
            Section {
                BrowserSpaceIconPicker(branding: $customization.branding, symbol: $customization.symbol)
            } header: {
                CrestSettingsSectionHeading(title: "Icon")
            }
            .browserSetupRaisedRows()
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
    }

    @ViewBuilder
    private var heading: some View {
        if let icon {
            VStack(alignment: .leading, spacing: CrestSpacing.medium) {
                HStack(alignment: .center) {
                    BrowserSpaceIdentityIcon(identity: icon, size: BrowserSetupSpacePageMetrics.iconSize)
                    Spacer(minLength: CrestSpacing.small)
                    if let preview {
                        Button("Preview", systemImage: "eye", action: preview)
                            .buttonStyle(.crestSecondary)
                            .accessibilityIdentifier("setup-preview")
                    }
                }
                name
            }
        } else {
            name
        }
    }

    /// The page's name over the Space's name field.
    @ViewBuilder
    private var name: some View {
        if let title {
            BrowserSetupPageHeading(title)
        } else {
            BrowserSetupPageHeading(
                verbatim: customization.name.isEmpty
                    ? String(localized: "Untitled Space") : customization.name)
        }
    }
}

enum BrowserSetupSpacePageMetrics {
    static let iconSize: CGFloat = 76
}
