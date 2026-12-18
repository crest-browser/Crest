import SwiftUI

/// The address field as the layout editor draws it: the sidebar's own field
/// showing the address the window's field shows, still, with none of the
/// page's controls, so the editor never becomes a second place a site's
/// prompt opens from.
struct BrowserLayoutAddressPicture: View {
    // MARK: - Variables

    let context: BrowserLayoutPieceContext

    /// A morph of its own, so the picture never stands in for the window's
    /// field when the command palette opens.
    @Namespace private var morph

    // MARK: - Actions - Presentation

    var body: some View {
        if let space = context.model.browser.shownSpace {
            BrowserSidebarAddressField(configuration: configuration(in: space))
                .modifier(SurfaceToneAppearance())
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(LayoutPieceKind.addressField.title))
        }
    }

    private func configuration(in space: SpaceModel) -> BrowserSidebarAddressFieldConfiguration {
        let model = context.model
        let page = model.pages.activePage
        let tab = model.browser.selectedTabID(in: space.id).flatMap { space.shownTab($0) }
        return BrowserSidebarAddressFieldConfiguration(
            text: .constant(model.addressBinding.wrappedValue),
            isEditing: .constant(false),
            displayAddress: page?.live.displayAddress ?? tab?.displayAddress,
            isSecure: PageSecurity.isSecure(page: page?.live, storedAddress: tab?.url),
            progress: 0,
            isLoading: false,
            hasResidentPage: page != nil,
            hasActiveSite: false,
            capabilities: BrowserInteractionCapabilities(),
            activate: nil,
            submit: {},
            morphNamespace: morph,
            spaceID: space.id,
            spaceHasAddress: tab?.url?.isEmpty == false,
            branding: space.settings.look
        )
    }
}
